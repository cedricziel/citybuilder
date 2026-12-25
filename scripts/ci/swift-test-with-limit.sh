#!/bin/sh
# Runs one package's tests with a time limit, so a frozen test run fails in
# minutes rather than at the job's limit (#549). Builds first, outside the
# limit.
#
# A run past the limit is recorded and, when no test had failed, run once more.
# If that run passes, the script passes with a warning that names the tests the
# frozen run left unfinished. A failed test is never run again.
#
# Usage: swift-test-with-limit.sh <package path> <seconds> [swift test arguments]
#
# FREEZE_DIAGNOSTICS is the directory for what a frozen run leaves behind.
# FREEZE_TOOL_LIMIT is how long, in seconds, each debugging tool may take.
package=$1
limit=$2
shift 2

diagnostics=${FREEZE_DIAGNOSTICS:-${TMPDIR:-/tmp}/freeze-diagnostics}
tool_limit=${FREEZE_TOOL_LIMIT:-60}

swift build --package-path "$package" --build-tests "$@" || exit 1

log=$(mktemp)

# Fails when the process is still running after that many seconds.
finishes_within() {
    left=$2
    while kill -0 "$1" 2>/dev/null; do
        [ "$left" -gt 0 ] || return 1
        sleep 1
        left=$((left - 1))
    done
}

# Runs a debugging tool, which can itself hang on a stuck process.
bounded() {
    "$@" 2>&1 &
    tool=$!
    if ! finishes_within "$tool" "$tool_limit"; then
        kill -9 "$tool"
        echo "stopped after $tool_limit seconds"
    fi
    wait "$tool" 2>/dev/null
}

descendants() {
    for child in $(pgrep -P "$1"); do
        echo "$child"
        descendants "$child"
    done
}

# The tests that started and never finished, one per line.
unfinished() {
    awk '/ Test .* started\.$/ { name = $0; sub(/^.* Test /, "", name); sub(/ started\.$/, "", name); running[name] = 1 }
         / Test .* (passed|failed) after / { name = $0; sub(/^.* Test /, "", name)
             sub(/( with [0-9]+ test cases)? (passed|failed) after .*$/, "", name); delete running[name] }
         END { delete running["run"]; for (name in running) print name }' "$log"
}

# Saves what shows where a frozen run is stuck: a sample of each process, then
# for the processes running tests their Swift tasks and the main queue.
record() {
    into=$1
    mkdir -p "$into"
    cp "$log" "$into/log.txt"
    unfinished >"$into/still-running.txt"
    echo "Still running:"
    sed 's/^/  /' "$into/still-running.txt"

    runners=$(descendants "$2")
    for pid in $runners $2; do
        echo "--- sample of process $pid"
        bounded sample "$pid" 5 | tee "$into/sample-$pid.txt"
    done
    for pid in ${runners:-$2}; do
        echo "--- Swift tasks and main queue of process $pid"
        bounded swift-inspect dump-concurrency "$pid" >"$into/tasks-$pid.txt"
        # lldb stops the process, so it goes last.
        # shellcheck disable=SC2016 # the backticks are for lldb, not the shell
        bounded lldb --batch -p "$pid" \
            -o "thread backtrace all" \
            -o 'expression -l objc -O -- (id)&_dispatch_main_q' \
            -o 'memory read --format x --size 8 --count 16 `(void *)&_dispatch_main_q`' \
            -o "expression -l objc -O -- (id)CFRunLoopGetMain()" \
            -o "detach" >"$into/lldb-$pid.txt"
        cat "$into/tasks-$pid.txt" "$into/lldb-$pid.txt"
    done
}

# One test run. Sets `status` when it finished; fails when it froze, after
# recording it in the given directory and killing it.
run_tests() {
    into=$1
    shift
    # Unbuffered, or the lines still in a buffer are lost with the killed run:
    # tests that started, and even ones that failed.
    NSUnbufferedIO=YES swift test --package-path "$package" --skip-build "$@" >"$log" 2>&1 &
    tests=$!
    tail -f "$log" &
    follow=$!

    frozen=
    finishes_within "$tests" "$limit" || frozen=yes
    if [ -z "$frozen" ]; then
        wait "$tests"
        status=$?
        sleep 1
    fi
    # Waiting for it keeps the shell from reporting the kill.
    kill "$follow"
    wait "$follow" 2>/dev/null
    [ -n "$frozen" ] || return 0

    echo "::error::$package tests ran past $limit seconds"
    processes="$(descendants "$tests") $tests"
    record "$into" "$tests"
    # shellcheck disable=SC2086 # one argument per process
    kill -9 $processes 2>/dev/null
    wait "$tests" 2>/dev/null
    return 1
}

finish() {
    rm -f "$log"
    exit "$1"
}

run_tests "$diagnostics/run-1" "$@" && finish "$status"

if grep -qE 'recorded an issue| Test .* failed after ' "$diagnostics/run-1/log.txt"; then
    echo "::error::$package had a failed test before it froze, so it is not run again"
    finish 1
fi

echo "==> running $package tests once more"
run_tests "$diagnostics/run-2" "$@" || finish 1

if [ "$status" -eq 0 ]; then
    names=$(sed 's/%/%25/g' "$diagnostics/run-1/still-running.txt" | paste -s -d ';' - | sed 's/;/; /g')
    echo "::warning title=$package tests froze (#549)::Passed on a second run. Unfinished when frozen: $names"
fi
finish "$status"

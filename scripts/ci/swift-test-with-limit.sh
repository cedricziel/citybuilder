#!/bin/sh
# Runs one package's tests and fails them when they run past a time limit, so a
# frozen test run fails in minutes rather than at the job's limit. Builds first,
# outside the limit. On a timeout it names the tests still running and samples
# the test processes, whose main thread shows where it is stuck (#549).
#
# Usage: swift-test-with-limit.sh <package path> <seconds> [swift test arguments]
package=$1
limit=$2
shift 2

swift build --package-path "$package" --build-tests "$@" || exit 1

log=$(mktemp)
swift test --package-path "$package" --skip-build "$@" >"$log" 2>&1 &
tests=$!
tail -f "$log" &
follow=$!
# Waiting for it keeps the shell from reporting the kill.
stop_following() {
    kill "$follow"
    wait "$follow" 2>/dev/null
}

waited=0
while kill -0 "$tests" 2>/dev/null && [ "$waited" -lt "$limit" ]; do
    sleep 1
    waited=$((waited + 1))
done

if kill -0 "$tests" 2>/dev/null; then
    stop_following
    echo "::error::$package tests ran past $limit seconds"
    echo "Still running:"
    awk '/ Test .* started\.$/ { name = $0; sub(/^.* Test /, "", name); sub(/ started\.$/, "", name); running[name] = 1 }
         / Test .* (passed|failed) after / { name = $0; sub(/^.* Test /, "", name)
             sub(/( with [0-9]+ test cases)? (passed|failed) after .*$/, "", name); delete running[name] }
         END { delete running["run"]; for (name in running) print "  " name }' "$log"
    children=$(pgrep -P "$tests")
    for pid in $children $tests; do
        echo "--- sample of process $pid"
        sample "$pid" 5 2>/dev/null
    done
    # shellcheck disable=SC2086 # one argument per process
    kill -9 $children "$tests" 2>/dev/null
    rm -f "$log"
    exit 1
fi

wait "$tests"
status=$?
sleep 1
stop_following
rm -f "$log"
exit $status

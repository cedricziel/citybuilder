#!/usr/bin/env bash
# Installs the tools whose versions change CI results, at pinned
# versions verified by SHA-256, so a runner image or Homebrew update
# can't change lint results or sprite bytes. This file is the one place
# the versions live; README "Prerequisites" points here.
#
#   scripts/ci/install-pinned-tools.sh lint       SwiftFormat, SwiftLint, pre-commit
#   scripts/ci/install-pinned-tools.sh sprites    libimagequant (decides the atlas PNG bytes) and jpeg-turbo
#   scripts/ci/install-pinned-tools.sh xcodegen   XcodeGen
#   scripts/ci/install-pinned-tools.sh versions   print the pinned versions
#
# Limit of the Homebrew pins: Homebrew installs only the bottle its
# formula currently names, so the script cannot fetch an older version.
# Once a runner image's Homebrew moves a formula on (libimagequant
# 4.4.2, say), the digest check fails the job instead of installing the
# new bottle. Then bump the version and digests here and in the README,
# and for libimagequant re-render the atlases (`make sprites`) in the same
# PR. That limit is why XcodeGen is fetched from its own GitHub release
# zip with a digest: the runner image's tap moved 2.46.0 -> 2.48.0 and
# broke this job, and a release zip keeps the pin honest without a bump.
#
# Not pinned here: zlib. Pillow links the zlib the runner image (or your
# macOS) ships, and it decides the compressed PNG bytes, so a new image
# can change atlas bytes without any formula changing.
set -euo pipefail

SWIFTFORMAT_VERSION=0.63.1
SWIFTFORMAT_SHA256=385ef1a263ba28685157b98c5536b9c9105e124518f28b7ef8a2bee4b167eaeb
SWIFTFORMAT_LINUX_SHA256=9e10090e0213378c68cedb42adc2c6461916a9c8e457cf452b5585b84096c333

SWIFTLINT_VERSION=0.65.1
SWIFTLINT_SHA256=c1e429b0599cf1b516f369a2d9ec04eaf0e436f3c12b637df8851fa52ff694d0
SWIFTLINT_LINUX_SHA256=caeed6f4a679c35539ffaf124f6c4ab4a8416917f7d8796279dc52b74026059d

PRE_COMMIT_VERSION=4.6.2

# `art.finalize` quantizes every atlas PNG with it, so a new libimagequant
# can change every committed PNG. Bottle
# digests per macOS (27, 26, 15) come from
# https://formulae.brew.sh/api/formula/<formula>.json
LIBIMAGEQUANT_VERSION=4.4.1
LIBIMAGEQUANT_SHA256=(
    bc199055cc07090e3b88a54d48ae3d04502ff16dacb5c851846dc2719985cb09
    9fe68c59c0500f834deced30fcd58c965148988f238d51791d39c6c284d71684
    35636b9bf13cd99e77dec879e87736122925c790fec18da07dbcbea76083bdc6
)

JPEG_TURBO_VERSION=3.2.1
JPEG_TURBO_SHA256=(
    3f245f1914445713bba97fbee6b4f7cb379b4e9c91237d12e76ee52c1975ce0e
    d11374b84a9782d88a6f33409c564e92e172a3fb8658eb09aa297063c8271e61
    802413c7772789ae8c9d0444042e9a766bcff1beae3919ea5716022aa9dafce7
)

# XcodeGen comes from its own release zip. It finds its SettingPresets
# (`share/xcodegen`) from the path it was started as, so its own `bin`
# directory goes on PATH: a symlink or copy elsewhere silently loses them.
# The universal build runs natively on the arm64 runners.
XCODEGEN_VERSION=2.46.0
XCODEGEN_SHA256=4d9e34b62172d645eed6457cac13fc222569974098ef4ee9c3368bedf0196806

work="${RUNNER_TEMP:-$(mktemp -d)}/pinned-tools"
bin="$work/bin"

fetch() { # url sha256 dest
    local url="$1" sha="$2" dest="$3"
    curl --fail --silent --show-error --location --retry 3 "$url" -o "$dest"
    echo "$sha  $dest" | shasum -a 256 -c -
}

expect_version() { # tool want got
    echo "$1 $3"
    [[ "$3" == "$2" ]] || {
        echo "$1: want $2, got $3" >&2
        exit 1
    }
}

install_lint() {
    mkdir -p "$bin"
    local swiftformat_zip=swiftformat.zip swiftformat_sha="$SWIFTFORMAT_SHA256" swiftformat_exe=swiftformat
    local swiftlint_zip=portable_swiftlint.zip swiftlint_sha="$SWIFTLINT_SHA256"
    # The Linux builds are x86_64. SwiftLint's needs libxml2.so.2 and a Swift
    # toolchain for SourceKit. Its `swiftlint-static` needs neither, but it
    # skips every rule that uses SourceKit, `custom_rules` among them, and
    # still passes.
    if [[ "$(uname -s)" == Linux ]]; then
        swiftformat_zip=swiftformat_linux.zip swiftformat_sha="$SWIFTFORMAT_LINUX_SHA256"
        swiftformat_exe=swiftformat_linux
        swiftlint_zip=swiftlint_linux_amd64.zip swiftlint_sha="$SWIFTLINT_LINUX_SHA256"
    fi

    fetch "https://github.com/nicklockwood/SwiftFormat/releases/download/$SWIFTFORMAT_VERSION/$swiftformat_zip" \
        "$swiftformat_sha" "$work/swiftformat.zip"
    unzip -o -q "$work/swiftformat.zip" -d "$work/swiftformat"
    install -m 0755 "$work/swiftformat/$swiftformat_exe" "$bin/swiftformat"

    fetch "https://github.com/realm/SwiftLint/releases/download/$SWIFTLINT_VERSION/$swiftlint_zip" \
        "$swiftlint_sha" "$work/swiftlint.zip"
    unzip -o -q "$work/swiftlint.zip" -d "$work/swiftlint"
    install -m 0755 "$work/swiftlint/swiftlint" "$bin/swiftlint"

    python3 -m venv "$work/pre-commit"
    "$work/pre-commit/bin/pip" install --quiet "pre-commit==$PRE_COMMIT_VERSION"
    ln -sf "$work/pre-commit/bin/pre-commit" "$bin/pre-commit"

    if [[ -n "${GITHUB_PATH:-}" ]]; then echo "$bin" >>"$GITHUB_PATH"; fi
    expect_version swiftformat "$SWIFTFORMAT_VERSION" "$("$bin/swiftformat" --version)"
    expect_version swiftlint "$SWIFTLINT_VERSION" "$("$bin/swiftlint" version)"
    "$bin/pre-commit" --version
    echo "Pinned lint tools are in $bin; put it first on PATH."
}

# Without its SettingPresets XcodeGen only warns and writes a project
# with most build settings missing, so generate a throwaway one.
check_xcodegen_presets() {
    local dir="$work/xcodegen-check"
    mkdir -p "$dir"
    printf 'name: Check\ntargets:\n  Check:\n    type: tool\n    platform: macOS\n' >"$dir/project.yml"
    PATH="$1:$PATH" xcodegen generate --quiet --spec "$dir/project.yml"
    grep -q 'CLANG_ENABLE_OBJC_ARC = YES' "$dir/Check.xcodeproj/project.pbxproj" || {
        echo "xcodegen: SettingPresets did not resolve from $1" >&2
        exit 1
    }
}

install_xcodegen() {
    mkdir -p "$work"
    fetch "https://github.com/yonaskolb/XcodeGen/releases/download/$XCODEGEN_VERSION/xcodegen.zip" \
        "$XCODEGEN_SHA256" "$work/xcodegen.zip"
    unzip -o -q "$work/xcodegen.zip" -d "$work/xcodegen-release"
    local dir="$work/xcodegen-release/xcodegen/bin"
    if [[ -n "${GITHUB_PATH:-}" ]]; then echo "$dir" >>"$GITHUB_PATH"; fi
    expect_version xcodegen "$XCODEGEN_VERSION" \
        "$("$dir/xcodegen" --version | sed -E 's/^[^0-9]*//')"
    check_xcodegen_presets "$dir"
    echo "Pinned XcodeGen is in $dir; put it first on PATH."
}

# Homebrew no longer installs a bottle from a local file, so let it
# fetch the bottle its formula names, check that bottle against the
# pinned digest, and install from that cached file.
install_bottle() { # formula version sha256-macos27 sha256-macos26 sha256-macos15
    local formula="$1" version="$2" sha
    case "$(uname -m)_$(sw_vers -productVersion | cut -d. -f1)" in
        arm64_27) sha="$3" ;;
        arm64_26) sha="$4" ;;
        arm64_15) sha="$5" ;;
        *)
            echo "No pinned $formula bottle for this macOS; add its digest from" >&2
            echo "https://formulae.brew.sh/api/formula/$formula.json" >&2
            exit 1
            ;;
    esac
    export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALLED_DEPENDENTS_CHECK=1
    brew fetch --force "$formula"
    echo "$sha  $(brew --cache "$formula")" | shasum -a 256 -c - || {
        echo "$formula: Homebrew now names a different bottle than the pinned $version." >&2
        echo "Bump the pin (see the top of $0)." >&2
        exit 1
    }
    if brew list "$formula" >/dev/null 2>&1; then
        brew reinstall "$formula"
    else
        brew install "$formula"
    fi
    expect_version "$formula" "$formula $version" "$(brew list --versions "$formula")"
}

install_sprites() {
    install_bottle jpeg-turbo "$JPEG_TURBO_VERSION" "${JPEG_TURBO_SHA256[@]}"
    install_bottle libimagequant "$LIBIMAGEQUANT_VERSION" "${LIBIMAGEQUANT_SHA256[@]}"
}

case "${1:-}" in
    lint) install_lint ;;
    sprites) install_sprites ;;
    xcodegen) install_xcodegen ;;
    versions)
        echo "SwiftFormat $SWIFTFORMAT_VERSION"
        echo "SwiftLint $SWIFTLINT_VERSION"
        echo "pre-commit $PRE_COMMIT_VERSION"
        echo "libimagequant $LIBIMAGEQUANT_VERSION"
        echo "jpeg-turbo $JPEG_TURBO_VERSION"
        echo "XcodeGen $XCODEGEN_VERSION"
        ;;
    *)
        echo "usage: $0 lint|sprites|xcodegen|versions" >&2
        exit 2
        ;;
esac

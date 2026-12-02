#!/usr/bin/env bash
set -euo pipefail

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
    cat <<'HELP'
Usage: Scripts/package-macos.sh [output-directory]

Build and zip a HeadphoneKit.app bundle for the current Mac architecture.
The default output directory is dist/ at the repository root.

HEADPHONEKIT_SIGN_IDENTITY   Developer ID Application identity. Defaults to ad hoc signing.
HEADPHONEKIT_NOTARY_PROFILE  Optional notarytool keychain profile for notarization.
HELP
    exit 0
fi

if (( $# > 1 )); then
    printf 'Usage: %s [output-directory]\n' "$0" >&2
    exit 2
fi

if [[ "$(uname -s)" != "Darwin" ]]; then
    printf 'HeadphoneKit packaging requires macOS and the Xcode toolchain.\n' >&2
    exit 1
fi

# Homebrew can find an installed Xcode even when xcrun still selects the standalone tools.
xcodebuild_path="$(/usr/bin/xcrun --find xcodebuild 2>/dev/null || true)"
if [[ "$xcodebuild_path" != */Contents/Developer/usr/bin/xcodebuild ]]; then
    standard_xcode="/Applications/Xcode.app/Contents/Developer"
    if [[ ! -x "$standard_xcode/usr/bin/xcodebuild" ]]; then
        printf 'Select the full Xcode app in Xcode → Settings → Locations → Command Line Tools, or set DEVELOPER_DIR to its Contents/Developer directory.\n' >&2
        exit 1
    fi
    export DEVELOPER_DIR="$standard_xcode"
fi

swift_path="$(/usr/bin/xcrun --find swift 2>/dev/null || true)"
if [[ -z "$swift_path" || "$swift_path" == /Library/Developer/CommandLineTools/* ]]; then
    printf 'Could not find Swift in the selected Xcode toolchain. Open Xcode to finish its setup and try again.\n' >&2
    exit 1
fi
if [[ "${SDKROOT:-}" == /Library/Developer/CommandLineTools/* ]]; then
    unset SDKROOT
fi
printf 'Building with Swift at %s\n' "$swift_path"

project_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
output_dir="${1:-$project_root/dist}"
app_name="HeadphoneKit"
plist="$project_root/Configuration/Info.plist"
identity="${HEADPHONEKIT_SIGN_IDENTITY:--}"
notary_profile="${HEADPHONEKIT_NOTARY_PROFILE:-}"

if [[ -n "$notary_profile" && "$identity" == "-" ]]; then
    printf 'Notarization requires HEADPHONEKIT_SIGN_IDENTITY to specify a Developer ID Application identity.\n' >&2
    exit 2
fi

mkdir -p "$output_dir"
output_dir="$(cd "$output_dir" && pwd)"
stage="$(mktemp -d "$output_dir/.headphonekit.XXXXXX")"
trap 'rm -rf -- "$stage"' EXIT

version="$(/usr/bin/plutil -extract CFBundleShortVersionString raw -o - "$plist")"
if [[ ! "$version" =~ ^[0-9]+[.][0-9]+[.][0-9]+$ ]]; then
    printf 'CFBundleShortVersionString must contain three numeric components.\n' >&2
    exit 2
fi
architecture="$(uname -m)"
archive_name="$app_name-$version-$architecture.zip"
archive="$output_dir/$archive_name"
bundle="$stage/$app_name.app"
if [[ -d "$archive" ]]; then
    printf 'Archive path is occupied by a directory: %s\n' "$archive" >&2
    exit 2
fi

swift_build=(/usr/bin/xcrun swift build --package-path "$project_root" -c release)
if [[ "${HEADPHONEKIT_SWIFTPM_UNDER_HOMEBREW:-}" == "1" ]]; then
    # Homebrew already sandboxes formula builds. macOS rejects a nested SwiftPM sandbox.
    swift_build+=(--disable-sandbox)
fi
"${swift_build[@]}" --product "$app_name"
bin_dir="$("${swift_build[@]}" --show-bin-path)"

mkdir -p "$bundle/Contents/MacOS" "$bundle/Contents/Resources"
install -m 755 "$bin_dir/$app_name" "$bundle/Contents/MacOS/$app_name"
install -m 644 "$plist" "$bundle/Contents/Info.plist"
install -m 644 "$project_root/docs/research/licenses/xm6-control-MIT.txt" \
    "$project_root/docs/research/licenses/sonybridge-MIT.txt" "$bundle/Contents/Resources/"
/usr/bin/plutil -lint "$bundle/Contents/Info.plist"
/usr/bin/xcrun lipo "$bundle/Contents/MacOS/$app_name" -verify_arch "$architecture"

if [[ "$identity" == "-" ]]; then
    /usr/bin/codesign --force --sign - "$bundle"
else
    /usr/bin/codesign --force --options runtime --timestamp --sign "$identity" "$bundle"
fi
/usr/bin/codesign --verify --strict --verbose=2 "$bundle"

if [[ -n "$notary_profile" ]]; then
    submission="$stage/submission.zip"
    result="$stage/notarization.json"
    /usr/bin/ditto -c -k --keepParent "$bundle" "$submission"
    if ! xcrun notarytool submit "$submission" --keychain-profile "$notary_profile" \
        --wait --output-format json > "$result"; then
        cat "$result" >&2
        exit 1
    fi
    status="$(/usr/bin/plutil -extract status raw -o - "$result")"
    if [[ "$status" != "Accepted" ]]; then
        cat "$result" >&2
        exit 1
    fi
    xcrun stapler staple "$bundle"
    xcrun stapler validate "$bundle"
    /usr/bin/codesign --verify --strict --verbose=2 "$bundle"
fi

/usr/bin/ditto -c -k --keepParent "$bundle" "$stage/$archive_name"
/usr/bin/unzip -tq "$stage/$archive_name"
mv -f "$stage/$archive_name" "$archive"
printf '%s\n' "$archive"

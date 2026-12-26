#!/bin/sh
set -eu
cd "$(dirname "$0")/.."

if [ -z "${DEVELOPER_DIR:-}" ] && [ -d /Applications/Xcode.app/Contents/Developer ]; then
    export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi
case "$#:$*" in
    0:|1:--quick) set -- ;;
    1:--fuzz) set -- -DKERN_FUZZ Tests/DirectoryFuzz.swift ;;
    *) echo "Usage: $0 [--quick|--fuzz]" >&2; exit 64 ;;
esac

work="$(mktemp -d "${TMPDIR:-/tmp}/KernCareCore.XXXXXXXX")"
trap 'rm -rf "$work"' EXIT

# Compile these few files in one pass. Optimizing the host binary costs more
# than running the seeded cases. The Simulator suite still builds for Release.
unset SDKROOT IPHONEOS_DEPLOYMENT_TARGET SWIFT_EXEC
xcrun --sdk macosx swiftc -target "$(uname -m)-apple-macosx14.0" \
    -sdk "$(xcrun --sdk macosx --show-sdk-path)" \
    -swift-version 5 -strict-concurrency=complete -warnings-as-errors \
    -Onone -whole-module-optimization "$@" \
    Models/Facility.swift Services/FacilityDataService.swift \
    Scripts/VerifyCore.swift -o "$work/checks"
"$work/checks" Resources/kern_facilities_seed.json

#!/bin/sh
set -eu
cd "$(dirname "$0")/.."

work="$(mktemp -d "${TMPDIR:-/tmp}/KernCareCore.XXXXXXXX")"
trap 'rm -rf "$work"' EXIT

# A build phase inherits iOS settings. Compile the independent checks for this Mac.
unset SDKROOT IPHONEOS_DEPLOYMENT_TARGET SWIFT_EXEC
xcrun --sdk macosx swiftc -target "$(uname -m)-apple-macosx14.0" \
    -sdk "$(xcrun --sdk macosx --show-sdk-path)" \
    -swift-version 5 -strict-concurrency=complete -warnings-as-errors -O -whole-module-optimization \
    Models/Facility.swift Services/FacilityDataService.swift \
    Scripts/VerifyCore.swift Tests/DirectoryFuzz.swift -o "$work/checks"
"$work/checks" Resources/kern_facilities_seed.json

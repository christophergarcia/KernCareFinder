# Verification

Verified December 6, 2026 with Xcode 27.2, iOS Simulator SDK 27.2, Swift 5 language mode, iOS 17 deployment target.

## Build

The shared scheme's `build-for-testing` completed successfully for arm64 iOS Simulator. This compiles the application, all five SwiftUI preview declarations and the XCTest bundle. Strict concurrency checking and Swift warnings-as-errors are enabled. No Swift compiler warnings or deprecated MapKit API diagnostics were emitted. Xcode emits an App Intents metadata extraction notice because this app has no App Intents dependency, plus environment-level simulator service diagnostics.

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild \
  -project KernCareFinder.xcodeproj -scheme KernCareFinder \
  -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath /tmp/KernCareBuild CODE_SIGNING_ALLOWED=NO ARCHS=arm64 \
  'OTHER_SWIFT_FLAGS=-Xfrontend -disable-sandbox' build-for-testing
```

The compiler sandbox override is required only by this restricted execution environment; it is not committed as a project setting.

## Executed core checks

The native macOS harness compiled the actual `Facility.swift` and `FacilityDataService.swift` with strict concurrency and warnings-as-errors and passed:

- All 14 seed records decode and validate.
- City/ZIP searches and category filters return expected IDs.
- Ridgecrest sorts first from its own coordinates; distances are monotonic.
- Bakersfield/Ridgecrest straight-line distance is approximately 78 miles.
- SwiftData insert/save/fetch works in memory.
- Seeding an existing store preserves its record count.
- Unconfigured refresh throws and preserves cached records.

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcrun swiftc \
  -swift-version 5 -strict-concurrency=complete -warnings-as-errors \
  -Xfrontend -disable-sandbox -module-cache-path /tmp/kern-module-cache \
  Models/Facility.swift Services/FacilityDataService.swift \
  Scripts/VerifyCore.swift -o /tmp/kern-verify
/tmp/kern-verify Resources/kern_facilities_seed.json
```

CoreData emitted an environment notification-registration diagnostic; all assertions passed.

## Still requires a simulator/device

XCTest execution and rendered preview inspection could not run because CoreSimulator services are inaccessible in this session. Run the shared scheme's tests in Xcode. Check first launch in airplane mode, VoiceOver, large Dynamic Type, optional/denied/revoked location, repeated map-pin selection, call buttons, directions, and persisted data after restart. No remote CHHS integration test is claimed: resource ID/schema configuration is intentionally pending. Pins are approximate; tests do not prove legal county polygon membership or entrance accuracy.

# Kern Care Finder

Native iOS 17+ SwiftUI directory for behavioral health and substance use services in Kern County. No third-party packages, accounts, analytics, or personal health records.

## Open and run

Open `KernCareFinder.xcodeproj`, select the shared **KernCareFinder** scheme and an iOS 17+ simulator or device, then Run. For a device, choose your development team under Signing & Capabilities. Use Xcode 15.3+ (Swift 5.10+). The project uses Swift 5 language mode.

```sh
xcodebuild -project KernCareFinder.xcodeproj -scheme KernCareFinder \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
xcodebuild -project KernCareFinder.xcodeproj -scheme KernCareFinder \
  -destination 'platform=iOS Simulator,name=iPhone 16' test
```

Replace the test destination with an installed simulator. If command-line tools are selected, prefix commands with `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`.

## Behavior and organization

- `App/`: persistent SwiftData container and synchronous, transactional first-launch seeding. Startup failures preserve access to Crisis Help.
- `Models/`: facility records, validation, category/search filtering, deterministic sorting and straight-line distances.
- `Services/`: JSON seeding, optional location (requested on launch) and configurable paginated refresh.
- `Views/`: map/list switch, service chips, details, crisis calls and directory status.
- `Resources/`: 14 bundled facility/program records and privacy manifest.
- `Tests/`: XCTest decoding, rural coverage, Kern County polygon checks, address/ZIP and NANP phone/`tel:` URL validation, Crisis Help hotline checks, Apple Maps directions URL checks, filtering, distance, seed upgrade/idempotency and failed-refresh checks.
- `Scripts/VerifyCore.swift`: native macOS smoke harness for the actual model and data service.
- `Scripts/VerifyAddresses.swift`: Apple MapKit (`MKLocalSearch`) verification script that validates all bundled addresses resolve to the matching street number, city, ZIP, and within 50 m of their stored coordinates.

Details/search work without internet immediately. Apple map tiles are not bundled or guaranteed offline. Calls require phone service; Apple Maps directions can require connectivity. Location permission is requested on launch (and can be refreshed from the location button); denied or unavailable location falls back to city/name ordering. Location stays in memory; search terms are never persisted. The store contains public facility data only. UserDefaults stores only sync metadata.

## Refresh integration

`FacilityDataService.resourceID` is intentionally empty: Refresh Directory explains that remote refresh is unconfigured. Supply a vetted CHHS datastore resource ID and adapt `CKANRecord` to its actual field names before enabling it. The current adapter expects flat normalized `FacilityRecord` fields plus `county`, ISO-8601 dates, and numeric coordinates. It paginates `datastore_search`, filters Kern records, validates the entire batch, and upserts by ID without deleting cached facilities. Failed network/decode/save operations leave cached records and the previous sync date intact. No background refresh occurs.

## Seed provenance and limitations

Public pages checked December 6, 2026:

- [KernBHRS crisis services](https://www.kernbhrs.org/services/crisis-services): crisis/access contacts and hours.
- [KernBHRS family handbook](https://www.kernbhrs.org/home/showpublisheddocument/18387/638670057742970000): Mary K. Shell address.
- [Clarvida locations](https://www.clarvida.com/california/locations/): rural clinics, Bakersfield clinics, addresses and phones.
- [Clinica Sierra Vista locations](https://clinicasierravista.org/locations/): Delano behavioral health/SUD.
- [Bakersfield Behavioral](https://www.bakersfieldbehavioral.com/): hospital contact and services.
- [Bakersfield Recovery Services](https://bakersfieldrecoveryservices.com/) and [KernBHRS directory](https://www.kernbhrs.org/home/showpublisheddocument/15813/639135862372100000): Lincoln Street residential program and address; phone routes to provider intake.

Coordinates are geocoded against Apple MapKit for the listed street addresses and verified within 50 m by `Scripts/VerifyAddresses.swift`, though suite and parking entrances can still vary in multi-unit buildings. Unknown hours and walk-in policies are explicitly marked for confirmation; `acceptsWalkIns == false` means unconfirmed, not a verified refusal. Verify current services, entrances, and licensing before public release. `lastUpdated` reflects this seed review, not provider attestation.

## Verification in this environment

Xcode 27.2 compiled the app, previews and XCTest target for arm64 iOS Simulator with strict concurrency and Swift warnings treated as errors. This sandbox requires the local compiler override `OTHER_SWIFT_FLAGS='-Xfrontend -disable-sandbox'` to allow Apple macro plugins; that override is not saved in the project. Simulator services are inaccessible, so XCTest execution and visual/device QA remain unverified. The native harness separately exercises actual model/service logic; see `VERIFICATION.md` for results.

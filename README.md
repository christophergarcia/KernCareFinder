<h1 align="center">
  <img src="Website/assets/icon-256.png" width="80" alt=""><br>
  Care Finder
</h1>

<p align="center">Find mental health and substance use services in Kern County, California. Look up addresses and phone numbers offline on iPhone or iPad.</p>

<p align="center">
  <a href="https://cmgarcia.com/kerncarefinder/">Product page</a> ·
  <a href="https://cmgarcia.com/kerncarefinder/#tour">App tour</a> ·
  <a href="https://cmgarcia.com/">Christopher Garcia</a>
</p>

<p align="center">
  <img src="Website/assets/map_dark.png" width="29%" alt="Kern County map in dark mode with facility pins and the county boundary">
  &nbsp;
  <img src="Website/assets/list_light.png" width="29%" alt="Two clinics in the search results for Wasco">
  &nbsp;
  <img src="Website/assets/detail_light.png" width="29%" alt="Address, phone number and directions for Clarvida Wasco Children">
</p>

## Find a service

The [bundled directory](Resources/kern_facilities_seed.json) contains 14 facility and program records. Search by name, city, or ZIP code, then narrow the results to **Crisis**, **Inpatient**, **Residential**, **Outpatient**, **Substance Use**, or **Youth**.

For example, search for **Wasco** to see two clinics. Choose **Youth** to narrow the list to **Clarvida Wasco Children**. Open the listing to find the address and phone number.

Every launch starts on **Map**. Tap **List** to browse the same filtered results. Wider screens show the map and list side by side.

- **Offline access.** Search, filters, facility details, and provider phone numbers work from the first launch. Calls require phone service. Map tiles and Apple Maps directions may require internet access.
- **Optional location.** The app requests location access on launch to sort by straight-line distance. Otherwise, results sort by city and name. Use the sort menu above the results to switch between city and distance. Location stays in memory, and the app saves no search history or personal health records.
- **Crisis Help.** Open the toolbar’s **Crisis Help** sheet to call a listed service or copy a number if calling is unavailable. The sheet remains accessible if the directory fails to load.

**Call ahead** to confirm hours, eligibility, and walk-in availability. An unconfirmed walk-in policy means the directory has no verified answer. Map pins may differ from the entrance or parking area.

## Run in Xcode

Open `KernCareFinder.xcodeproj`, select **KernCareFinder**, and choose an iPhone or iPad running iOS or iPadOS 17 or later. The project builds with Xcode 27.2 using native Apple frameworks. Choose your development team under **Signing & Capabilities** for a physical device. Press **⌘R** to run or **⌘U** for the [tests](Tests/KernCareFinderTests.swift).

```sh
xcodebuild -project KernCareFinder.xcodeproj -scheme KernCareFinder \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
xcodebuild -project KernCareFinder.xcodeproj -scheme KernCareFinder \
  -destination 'platform=iOS Simulator,name=iPhone 17' test
```

Replace `iPhone 17` with an installed simulator. If your shell points to Command Line Tools, set `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` for these commands. [Earlier verification notes](VERIFICATION.md) cover the original sandbox and the standalone checks.

## Replay the tests

The 18 hosted tests cover the bundled records, service filters, map boundaries, sorting, call and directions URLs, cache recovery, display name and location prompt. The [UI tests](Tests/KernCareFinderUITests.swift) use 120 synthetic listings in memory. They skip live location services, map tiles, calls and external directions.

The Xcode scheme and Swift module retain the name `KernCareFinder`. The bundle identifier `org.kerncare.finder` and the `/kerncarefinder/` URL stay the same for existing installations and bookmarks.

### Builds, pushes and releases

[GitHub Actions](.github/workflows/ios.yml) runs the push checks on every push and pull request. A local commit adds no test run.

Each app build starts with `Scripts/check-core.sh --quick`. It compiles the production model and data service on macOS and checks the bundled records, search, sorting and in-memory storage. A failure stops the build.

Boot one isolated iPhone Simulator or pass its UDID as the final argument to [`Scripts/verify.sh`](Scripts/verify.sh). For browser checks, install Chrome and activate the Python environment described in [check_web.py](Scripts/check_web.py).

| When | Run from the project root |
| --- | --- |
| Local smoke test (default) | `Scripts/verify.sh && python Scripts/check_web.py` |
| Push | `Scripts/verify.sh --push && python Scripts/check_web.py --push` |
| Release | `Scripts/verify.sh --full && python Scripts/check_web.py --full` |

Each mode runs the seeded host suite once and all 18 hosted tests. The default reuses Debug build products, runs the standard-text offline journey and checks mobile copy, layout and accessibility in Chrome.

Push and release checks use a fresh optimized Simulator build, add large text and exercise both browser layouts. **Use `--full` on both commands before release.** This adds `testPerformanceBudgets`, checks the measurements in its Xcode result bundle and enforces the browser limits.

Each functional UI test launches once and runs one accessibility audit. On Simulator, these two tests disable UIKit animations with `-skipTestAnimations`. The release benchmark runs with normal animations on all 120 rows.

- **Offline directory.** Check the unavailable map, fallback to city sorting without location, directory status, privacy text and Crisis Help. Filter on Map, switch to List, audit the controls, scroll down and back, open a facility and recover from an empty search. Crisis Help and the Inpatient filter must have at least 4.5 to 1 rendered contrast.
- **Accessibility Large Text.** Check that the first row fits at the requested size, then audit Facility details for clipping, descriptions, hit regions and traits. Both text sizes check the full facility number, nonoverlapping actions and 44-point minimum targets without placing calls or opening directions.

The Simulator limits are 8 seconds to usable content and 9 seconds for the first and each repeated fast swipe pair, including XCTest waits. After a warm-up, `verify.sh` requires at least two recorded measurements of each metric. Peak physical memory must stay at or below 80,000 kB and scroll plus deceleration at or below 3.4 seconds. These regression limits depend on the fixture and device. Screen-reader review and physical-device profiling remain separate.

The push and release browser checks serve the product page locally in Chrome. They pair a **390×844 touch phone in light mode** with a **1366×900 desktop in dark mode**. Each pass checks copy and link previews, layout at 100% and 200% text, keyboard navigation, demo playback, theme changes in the demo and tour, reduced-motion stills and telephone links. Each runs one axe WCAG AA audit. Local budgets are 2.5 seconds to usable controls, 32 MiB of sampled JavaScript heap and 500 ms to respond to each fast scroll. Use `--seed 20261224` to replay the default keyboard sequence or `--live` to verify the public page after publishing.

### Individual checks

The [host suite](Scripts/check-core.sh) adds **10,000 seeded cases** covering 4,000 phone numbers, 4,000 records with randomized service labels and 100 sequences of 20 search, filter and distance steps. Another **25 in-memory SwiftData steps** check updates, duplicate rejection and recovery. To replay independently or vary the seed, run

```sh
KERN_FUZZ_SEED=20261224 Scripts/check-core.sh --fuzz
```

The same seed also selects one filter and facility in the offline UI test. `KERN_FUZZ_SEED=20261224 Scripts/verify.sh --push "$UDID"` checks Inpatient. Use `20261225` to replay the Crisis path.

Verify live map pins separately in the normal app. To inspect the bundled listings in Simulator without location requests, map tiles, or changes to the saved directory, launch with the `-previewBundledDirectory` argument. To repeat the optimized Simulator run on the same device, set `UDID` to its identifier and use

```sh
xcodebuild -project KernCareFinder.xcodeproj -scheme KernCareFinder \
  -configuration Release ENABLE_TESTABILITY=YES -parallel-testing-enabled NO \
  -destination "platform=iOS Simulator,id=$UDID" test
```

## Maintain the directory

[FacilityDataService](Services/FacilityDataService.swift) loads the bundled JSON into SwiftData. It inserts missing records and updates older ones by stable ID. Keep IDs unchanged when correcting a listing and advance `lastUpdated` for the revised record. This date records when the directory entry changed.

**Remote refresh is unconfigured.** The app ships with an empty `resourceID` and performs no background refresh. To enable **Refresh Directory**, select a vetted California Health and Human Services resource and match `CKANRecord` to its schema. The current adapter expects flat facility fields, a county, ISO 8601 dates, and numeric coordinates. It validates the paginated results before saving and preserves the cache and last sync date on failure.

- [Facility queries](Models/Facility.swift) handle search, filtering, and distance sorting. [County boundary checks](Models/KernCountyBoundary.swift) use the [bundled polygon](Resources/kern_county.geojson).
- [VerifyCore](Scripts/VerifyCore.swift) exercises the model and local store on macOS. [VerifyAddresses](Scripts/VerifyAddresses.swift) compares street numbers, cities, ZIP codes, and stored coordinates against MapKit search results with a 50-meter tolerance.

## Directory sources

The initial directory review on December 6, 2026, drew on these county and provider listings. Check with the provider for current services.

- [KernBHRS crisis services](https://www.kernbhrs.org/services/crisis-services), [family handbook](https://www.kernbhrs.org/home/showpublisheddocument/18387/638670057742970000), and [provider directory](https://www.kernbhrs.org/home/showpublisheddocument/15813/639135862372100000) for crisis contacts, Mary K. Shell, and residential programs.
- [Clarvida](https://www.clarvida.com/california/locations/) and [Clinica Sierra Vista](https://clinicasierravista.org/locations/) for outpatient and rural clinics.
- [Bakersfield Behavioral Healthcare Hospital](https://www.bakersfieldbehavioral.com/) and [Bakersfield Recovery Services](https://bakersfieldrecoveryservices.com/) for hospital and residential care.

## License

The [MIT License](LICENSE) permits free use, modification, and distribution, including in commercial products. Keep Christopher Garcia’s copyright notice and the MIT permission notice in all copies or substantial portions of the software.

Third-party data retains its original terms. The [directory sources](#directory-sources) document the facility listings. [Kern County GIS](https://maps.kerncounty.com/arcgis/rest/services/AgComm/bound_service/MapServer/0) supplied the [county boundary](Resources/kern_county.geojson).

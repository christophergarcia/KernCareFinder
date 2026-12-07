# Repository Guidelines

## Project Structure & Module Organization

`App/` owns application startup and SwiftData seeding. `Models/Facility.swift` defines persistent records, service categories, validation, search, and distance sorting. `Services/` contains bundle loading, CHHS refresh, and optional location access. Keep SwiftUI screens in `Views/`, bundled data in `Resources/`, and XCTest cases in `Tests/`. `Scripts/VerifyCore.swift` provides a native macOS smoke harness.

## Build, Test, and Development Commands

Open `KernCareFinder.xcodeproj` and select the shared KernCareFinder scheme. Build for iOS 17 or later using Xcode 15.3 or later:

```sh
xcodebuild -scheme KernCareFinder -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
xcodebuild -scheme KernCareFinder -destination 'platform=iOS Simulator,name=iPhone 16' test
```

Use an installed simulator name. Read README.md for command-line developer directory configuration and sandbox limitations.

## Coding Style & Naming Conventions

Use four-space indentation, UpperCamelCase types, and lowerCamelCase properties and methods. Match filenames to their primary type. Use native Apple frameworks only. Prefer iOS 17 Map(position:) and Marker APIs. Keep observable UI state on the main actor and explicitly bridge location delegate callbacks. Swift compiler warnings are treated as errors.

## Testing Guidelines

Use XCTest with descriptive `test…` method names. Cover decoding failures, category/search intersections, distance ordering, repeat seeding, and cache preservation. No coverage percentage is mandated. Keep seed identifiers stable when adding fixtures. Coordinate bounds are sanity checks; verify actual facility entrances separately. Compile previews after UI changes and check large text, denied location access, and airplane mode on a simulator or device.

## Commit & Pull Request Guidelines

No existing Git history establishes a commit convention. Use short imperative subjects describing one change. Include behavior changes, validation results, known limitations, and linked issues in pull requests. Add screenshots for UI changes and cite authoritative sources when editing facility data.

## Privacy & Data Integrity

Never store health information, search history, or user coordinates. Preserve offline data when refresh fails. Configure and validate the CHHS resource/schema before enabling refresh. Document uncertain hours, walk-in policies, and approximate pins honestly.

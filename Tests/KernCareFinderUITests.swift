import UIKit
import XCTest

@MainActor final class KernCareFinderUITests: XCTestCase {

    @MainActor
    private func reviewApp(largeText: Bool = false) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launchArguments.append("-offlineDirectoryTest")
        if largeText {
            app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"]
        }
        return app
    }

    private func launchOfflineDirectory(largeText: Bool = false) -> XCUIApplication {
        let app = reviewApp(largeText: largeText)
        app.launchArguments.append("-skipTestAnimations")
        app.launch()
        assertDirectoryTitle(app)
        return app
    }

    // waitForExistence polls even when the element is already on screen.
    private func require(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.exists || element.waitForExistence(timeout: 4),
                      "Missing \(element)", file: file, line: line)
    }

    private func assertDirectoryTitle(_ app: XCUIApplication) {
        require(app.navigationBars["Care Finder"])
    }

    func testOfflineDirectory() throws {
        let app = launchOfflineDirectory()
        require(app.staticTexts["County map unavailable"])
        let allResults = app.staticTexts["Offline directory · 120 results"]
        require(allResults)
        try assertContrast(app.buttons["Crisis Help"])
        try assertContrast(app.buttons["Inpatient"])

        // Without location access, choosing distance must leave the city sort in place.
        let sort = app.buttons["Sort results"]
        sort.tap()
        app.buttons["By distance"].tap()
        require(app.alerts["Location unavailable"])
        app.buttons["OK"].tap()
        XCTAssertEqual(sort.value as? String, "By city")

        app.buttons["Directory status and refresh"].tap()
        require(app.staticTexts["120 listings available offline"])
        let privacy = NSPredicate(format: "label BEGINSWITH %@", "Searches stay on this device. Care Finder doesn’t save")
        let privacyText = app.staticTexts.matching(privacy).firstMatch
        if !privacyText.exists { app.swipeUp() }
        require(privacyText)
        app.buttons["Done"].tap()

        app.buttons["Crisis Help"].tap()
        require(app.staticTexts["Help is a call away"])
        let disclaimer = NSPredicate(format: "label BEGINSWITH %@", "Care Finder can’t provide emergency care.")
        require(app.staticTexts.matching(disclaimer).firstMatch)
        for label in ["Call 988 Suicide & Crisis Lifeline, 988",
                      "Call KernBHRS 24/7 Crisis & Access Line, 1-800-991-5272",
                      "Call Emergency Services, 911"] {
            checkAction(app.buttons[label])
        }
        app.buttons["Done"].tap()

        // One seeded choice exercises a filter and its matching detail without a tour of every row.
        let seed = try XCTUnwrap(UInt64(ProcessInfo.processInfo.environment["KERN_FUZZ_SEED"] ?? "20261224"))
        let draw = seed &* 6364136223846793005 &+ 1442695040888963407
        let (category, name) = (draw >> 32).isMultiple(of: 2)
            ? ("Inpatient", "Sample Center 1") : ("Crisis", "Sample Center 0")
        print("KERN_FUZZ_SEED=\(seed), \(category), \(name)")
        let filter = app.buttons[category]
        filter.tap()
        app.buttons["List"].tap()
        assertDirectoryTitle(app)
        XCTAssertTrue(filter.isSelected)
        require(app.staticTexts["Offline directory · 20 results"])
        let row = app.buttons["\(name), \(category), Ash, 93200"]
        XCTAssertTrue(row.isHittable)
        try app.performAccessibilityAudit(for: [.elementDetection, .hitRegion, .sufficientElementDescription, .trait])

        // Cross the filtered list and return to the same result. The release
        // benchmark uses the full 120 rows and its original gesture velocity.
        let list = app.collectionViews.firstMatch
        let flick = XCUIGestureVelocity(rawValue: 4_600)
        list.swipeUp(velocity: flick)
        XCTAssertFalse(row.exists && row.isHittable)
        list.swipeDown(velocity: flick)
        XCTAssertTrue(row.isHittable)
        row.tap()
        require(app.navigationBars["Facility details"])
        require(app.staticTexts[name])
        require(app.staticTexts["Test hours"])
        checkFacilityActions(app, name: name)
        app.buttons["Done"].tap()

        let search = app.searchFields.firstMatch
        if !search.exists { app.buttons["Search"].tap() }
        search.tap()
        search.typeText("zz")
        let clear = app.buttons["Clear search and filters"]
        require(clear)
        clear.tap()
        require(allResults)
        XCTAssertTrue(app.buttons["All"].isSelected)
    }

    func testAccessibilityLargeText() throws {
        let app = launchOfflineDirectory(largeText: true)
        XCTAssertTrue(app.buttons["Crisis Help"].isHittable)
        app.buttons["List"].tap()
        let row = app.buttons["Sample Center 0, Crisis, Ash, 93200"]
        require(row)
        // This row contains a service, a name and a city. All three lines
        // must fit at the requested text size, independent of other tests.
        let traits = UITraitCollection(preferredContentSizeCategory: .accessibilityLarge)
        let minimum = UIFont.preferredFont(forTextStyle: .headline, compatibleWith: traits).lineHeight
            + 2 * UIFont.preferredFont(forTextStyle: .subheadline, compatibleWith: traits).lineHeight
        let frame = row.frame
        XCTAssertGreaterThanOrEqual(frame.height, minimum)
        XCTAssertTrue(app.frame.insetBy(dx: -1, dy: -1).contains(frame))
        XCTAssertFalse(row.label.contains("…"))
        row.tap()
        checkFacilityActions(app, name: "Sample Center 0")
        try app.performAccessibilityAudit(for: [.textClipped, .sufficientElementDescription, .hitRegion, .trait])
    }

    // Check the controls without activating telephone or directions links.
    @discardableResult
    private func checkAction(_ button: XCUIElement) -> CGRect {
        XCTAssertTrue(button.isHittable, button.label)
        let frame = button.frame
        XCTAssertGreaterThanOrEqual(frame.width, 44, button.label)
        XCTAssertGreaterThanOrEqual(frame.height, 44, button.label)
        return frame
    }

    private func checkFacilityActions(_ app: XCUIApplication, name: String) {
        let button = app.buttons["Call \(name), 1-877-555-0199"]
        require(button)
        if !button.isHittable { app.swipeUp() }
        let call = checkAction(button)
        let directions = checkAction(app.buttons["Directions"])
        // A wrapped digit makes the phone button taller than single-line Directions.
        XCTAssertLessThanOrEqual(call.height, directions.height + 1)
        XCTAssertTrue(directions.minX >= call.maxX || directions.minY >= call.maxY)
    }

    // Sample the rendered center of a text control, excluding the bezel and rounded corners.
    // The system contrast scanner can sample the surrounding material or another Duo display.
    @MainActor
    private func assertContrast(_ element: XCUIElement) throws {
        let image = try XCTUnwrap(element.screenshot().image.cgImage)
        let w = image.width, h = image.height
        var rgba = [UInt8](repeating: 0, count: w * h * 4)
        try rgba.withUnsafeMutableBytes { bytes in
            let context = try XCTUnwrap(CGContext(data: bytes.baseAddress, width: w, height: h,
                bitsPerComponent: 8, bytesPerRow: w * 4,
                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        }
        func linear(_ byte: UInt8) -> Double {
            let c = Double(byte) / 255
            return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        var samples = [Double]()
        for y in h/4 ..< 3*h/4 {
            for x in w/6 ..< 5*w/6 {
                let i = (y * w + x) * 4
                let red = linear(rgba[i]), green = linear(rgba[i+1]), blue = linear(rgba[i+2])
                samples.append(0.2126 * red + 0.7152 * green + 0.0722 * blue)
            }
        }
        samples.sort()
        guard samples.count >= 100 else { return XCTFail("Missing text pixels") }
        let contrast = (samples[samples.count * 98 / 100] + 0.05) / (samples[samples.count / 50] + 0.05)
        print("Rendered contrast for \(element.label): \(contrast)")
        XCTAssertGreaterThanOrEqual(contrast, 4.5, element.label)
    }

    @MainActor
    func testPerformanceBudgets() {
        let app = reviewApp()
        let start = ProcessInfo.processInfo.systemUptime
        app.launch()
        XCTAssertTrue(app.buttons["Sort results"].waitForExistence(timeout: 8))
        let launch = ProcessInfo.processInfo.systemUptime - start
        print("Launch to content including XCTest overhead: \(launch) s")
        XCTAssertLessThan(launch, 8)
        assertDirectoryTitle(app)
        app.buttons["List"].tap()
        let list = app.collectionViews.firstMatch
        XCTAssertTrue(list.waitForExistence(timeout: 4))
        let options = XCTMeasureOptions()
        options.iterationCount = 2
        // XCTest discards a warm-up. Also bound the very first interaction.
        var round = 0
        measure(metrics: [XCTMemoryMetric(application: app),
                          XCTOSSignpostMetric.scrollingAndDecelerationMetric], options: options) {
            let began = ProcessInfo.processInfo.systemUptime
            list.swipeUp(velocity: .fast)
            list.swipeDown(velocity: .fast)
            let elapsed = ProcessInfo.processInfo.systemUptime - began
            print("Scroll round \(round) including XCTest waits: \(elapsed) s")
            XCTAssertLessThan(elapsed, 9)
            round += 1
        }
        XCTAssertTrue(app.buttons["Sort results"].exists)
    }
}

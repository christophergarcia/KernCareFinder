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
        app.launch()
        XCTAssertTrue(app.buttons["Sort results"].waitForExistence(timeout: 8))
        assertDirectoryTitle(app)
        return app
    }

    private func assertDirectoryTitle(_ app: XCUIApplication) {
        XCTAssertTrue(app.navigationBars["Care Finder"].waitForExistence(timeout: 3))
    }

    private func assertCrisisHelp(_ app: XCUIApplication) {
        XCTAssertTrue(app.staticTexts["Help is a call away"].waitForExistence(timeout: 4))
        let disclaimer = NSPredicate(format: "label BEGINSWITH %@", "Care Finder can’t provide emergency care.")
        XCTAssertTrue(app.staticTexts.matching(disclaimer).firstMatch.exists)
    }

    @MainActor
    func testAccessibility() throws {
        let app = launchOfflineDirectory()
        XCTAssertTrue(app.buttons["Crisis Help"].isHittable)
        // Audit the control tree. Verify actual scaled geometry in a second launch below.
        try app.performAccessibilityAudit(for: [.elementDetection, .hitRegion, .sufficientElementDescription, .trait])
        try assertContrast(app.buttons["Crisis Help"])
        try assertContrast(app.buttons["Inpatient"])
        app.buttons["List"].tap()
        let firstRow = app.buttons["Sample Center 0, Crisis, Ash, 93200"]
        XCTAssertTrue(firstRow.waitForExistence(timeout: 4))
        assertDirectoryTitle(app)
        try app.performAccessibilityAudit(for: [.elementDetection, .hitRegion, .sufficientElementDescription, .trait])
        firstRow.tap()
        XCTAssertTrue(app.navigationBars["Facility details"].waitForExistence(timeout: 4))
        checkAction(app.buttons["Call Sample Center 0, 1-877-555-0199"])
        checkAction(app.buttons["Directions"])
        try app.performAccessibilityAudit(for: [.textClipped, .hitRegion, .sufficientElementDescription, .trait])
        app.buttons["Done"].tap()
        app.buttons["Crisis Help"].tap()
        assertCrisisHelp(app)
        for label in ["Call 988 Suicide & Crisis Lifeline, 988",
                      "Call KernBHRS 24/7 Crisis & Access Line, 1-800-991-5272",
                      "Call Emergency Services, 911"] {
            checkAction(app.buttons[label])
        }
        try app.performAccessibilityAudit(for: [.textClipped, .hitRegion, .sufficientElementDescription, .trait])
        app.buttons["Done"].tap()
        XCTAssertTrue(firstRow.waitForExistence(timeout: 4))
        assertDirectoryTitle(app)
    }

    @MainActor
    func testLongFacilityNumberFits() throws {
        for enlarged in [false, true] {
            let app = launchOfflineDirectory(largeText: enlarged)
            app.buttons["List"].tap()
            app.buttons["Sample Center 0, Crisis, Ash, 93200"].tap()
            let call = app.buttons["Call Sample Center 0, 1-877-555-0199"]
            XCTAssertTrue(call.waitForExistence(timeout: 5))
            let directions = app.buttons["Directions"]
            if !call.isHittable { app.swipeUp() }
            checkAction(call)
            checkAction(directions)
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = enlarged ? "Facility large text" : "Facility number"
            shot.lifetime = .keepAlways
            add(shot)
            XCTAssertFalse(call.frame.intersects(directions.frame))
            // A wrapped digit makes the phone button taller than the single-line Directions button.
            XCTAssertLessThanOrEqual(call.frame.height, directions.frame.height + 1)
            XCTAssertTrue(directions.frame.minX >= call.frame.maxX || directions.frame.minY >= call.frame.maxY)
            try app.performAccessibilityAudit(for: [.textClipped, .sufficientElementDescription, .hitRegion])
            app.terminate()
        }
    }

    // Check the controls without activating telephone or directions links.
    private func checkAction(_ button: XCUIElement) {
        XCTAssertTrue(button.isHittable, button.label)
        XCTAssertGreaterThanOrEqual(button.frame.width, 44, button.label)
        XCTAssertGreaterThanOrEqual(button.frame.height, 44, button.label)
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
    func testAccessibilityLargeText() throws {
        let normal = launchOfflineDirectory()
        normal.buttons["List"].tap()
        let original = normal.buttons["Sample Center 0, Crisis, Ash, 93200"].frame
        normal.terminate()

        let app = launchOfflineDirectory(largeText: true)
        XCTAssertTrue(app.buttons["Crisis Help"].isHittable)
        app.buttons["List"].tap()
        let text = app.buttons["Sample Center 0, Crisis, Ash, 93200"]
        XCTAssertTrue(text.exists)
        XCTAssertGreaterThan(text.frame.height, original.height * 1.15)
        XCTAssertTrue(app.frame.insetBy(dx: -1, dy: -1).contains(text.frame))
        XCTAssertFalse(text.label.contains("…"))
        try app.performAccessibilityAudit(for: [.textClipped, .sufficientElementDescription, .hitRegion])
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

    func testDirectoryControls() {
        let app = launchOfflineDirectory()
        app.buttons["Sort results"].tap()
        app.buttons["By distance"].tap()
        XCTAssertTrue(app.alerts["Location unavailable"].waitForExistence(timeout: 3))
        app.buttons["OK"].tap()
        XCTAssertEqual(app.buttons["Sort results"].value as? String, "By city")

        XCTAssertTrue(app.staticTexts["County map unavailable"].waitForExistence(timeout: 3))
        app.buttons["Inpatient"].tap()
        app.buttons["List"].tap()
        XCTAssertTrue(app.buttons["Inpatient"].isSelected)
        XCTAssertTrue(app.staticTexts["Offline directory · 20 results"].exists)
        XCTAssertTrue(app.buttons["Sample Center 1, Inpatient, Ash, 93200"].exists)

        app.buttons["Directory status and refresh"].tap()
        XCTAssertTrue(app.navigationBars["Directory status"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["120 listings available offline"].exists)
        let privacy = NSPredicate(format: "label BEGINSWITH %@", "Searches stay on this device. Care Finder doesn’t save")
        let privacyText = app.staticTexts.matching(privacy).firstMatch
        if !privacyText.exists { app.swipeUp() }
        XCTAssertTrue(privacyText.waitForExistence(timeout: 3))
        app.buttons["Done"].tap()
        assertDirectoryTitle(app)

        let search = app.searchFields.firstMatch
        if !search.exists { app.buttons["Search"].tap() }
        XCTAssertTrue(search.waitForExistence(timeout: 3))
        search.tap()
        search.typeText("No such center")
        let clear = app.buttons["Clear search and filters"]
        XCTAssertTrue(clear.waitForExistence(timeout: 3))
        clear.tap()
        XCTAssertTrue(app.staticTexts["Offline directory · 120 results"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["All"].isSelected)
    }

    func testOfflineDirectory() throws {
        let app = launchOfflineDirectory()
        XCTAssertTrue(app.buttons["List"].waitForExistence(timeout: 8))
        app.buttons["List"].tap()
        XCTAssertTrue(app.buttons["Map"].waitForExistence(timeout: 4))
        let seed: UInt64 = 20261224
        var state = seed
        func pick(_ count: Int) -> Int {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return Int((state >> 32) % UInt64(count))
        }

        func checkCount(_ count: Int) {
            let status = app.staticTexts["Offline directory · \(count) results"]
            XCTAssertTrue(status.exists || status.waitForExistence(timeout: 6), "seed \(seed), expected \(count) offline results")
        }
        checkCount(120)
        let list = app.collectionViews.firstMatch
        XCTAssertTrue(list.waitForExistence(timeout: 3))
        for _ in 0..<3 {
            list.swipeUp(velocity: .fast)
        }
        list.swipeDown(velocity: pick(2) == 0 ? .fast : .default)
        checkCount(120)

        for step in 0..<5 {
            let chip = ["Crisis", "Inpatient", "All"][pick(3)]
            let count = chip == "All" ? 120 : 20
            let showDetails = step == 0 || (step > 1 && pick(2) == 0)
            XCTContext.runActivity(named: "seed \(seed), step \(step), \(chip), details \(showDetails)") { _ in
                app.buttons[chip].tap()
                checkCount(count)
                if showDetails {
                    let rows = list.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Sample Center '"))
                    let frame = list.frame
                    let visible = rows.allElementsBoundByIndex.filter {
                        let cell = $0.frame
                        return cell.minY >= frame.minY && cell.maxY <= frame.maxY && $0.isHittable
                    }
                    guard !visible.isEmpty else { return XCTFail("No fully visible sample row") }
                    let row = visible[pick(visible.count)]
                    let name = String(row.label.prefix { $0 != "," })
                    row.tap()
                    XCTAssertTrue(app.navigationBars["Facility details"].waitForExistence(timeout: 3))
                    XCTAssertTrue(app.staticTexts[name].exists, "Expected \(name)")
                    XCTAssertTrue(app.buttons["Call \(name), 1-877-555-0199"].exists)
                    XCTAssertTrue(app.buttons["Directions"].exists)
                    XCTAssertTrue(app.staticTexts["Test hours"].exists)
                } else {
                    app.buttons["Crisis Help"].tap()
                    assertCrisisHelp(app)
                    XCTAssertTrue(app.buttons["Call 988 Suicide & Crisis Lifeline, 988"].exists)
                    XCTAssertTrue(app.buttons["Call KernBHRS 24/7 Crisis & Access Line, 1-800-991-5272"].exists)
                    XCTAssertTrue(app.buttons["Call Emergency Services, 911"].exists)
                }
                app.buttons["Done"].tap()
                checkCount(count)
            }
        }
        app.terminate()
        app.launch()
        // The map is the initial view again after terminating on the list.
        XCTAssertTrue(app.buttons["List"].waitForExistence(timeout: 8))
        assertDirectoryTitle(app)
        XCTAssertTrue(app.staticTexts["County map unavailable"].exists)
        XCTAssertFalse(app.buttons["Map"].exists)
        checkCount(120)
        XCTAssertTrue(app.buttons["All"].isSelected)
    }
}

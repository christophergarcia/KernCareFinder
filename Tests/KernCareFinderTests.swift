import XCTest
import SwiftData
import MapKit
@testable import KernCareFinder

@MainActor final class KernCareFinderTests: XCTestCase {
    private func records() throws -> [FacilityRecord] { try FacilityDataService.loadSeed() }
    private func facilities() throws -> [Facility] { try records().map(Facility.init(record:)) }

    func testCareFinderIdentity() throws {
        let app = Bundle.main
        XCTAssertEqual(app.bundleIdentifier, "org.kerncare.finder")
        XCTAssertEqual(app.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String, "Care Finder")
        let permission = try XCTUnwrap(app.object(forInfoDictionaryKey: "NSLocationWhenInUseUsageDescription") as? String)
        XCTAssertTrue(permission.hasPrefix("Care Finder "), permission)
    }

    func testSeedDecodesAndCoversRuralCommunities() throws {
        let records = try records()
        XCTAssertTrue((12...15).contains(records.count))
        XCTAssertEqual(Set(records.map(\.id)).count, records.count)
        for record in records {
            try record.validate()
            // Bounding-box sanity check, not a county polygon/geocoding assertion.
            XCTAssertTrue((34.8...35.81).contains(record.latitude))
            XCTAssertTrue((-119.95 ... -117.63).contains(record.longitude))
            XCTAssertFalse(record.phone.isEmpty)
        }
        XCTAssertTrue(Set(["Bakersfield", "Delano", "Ridgecrest", "Tehachapi", "Lake Isabella", "Taft"]).isSubset(of: Set(records.map(\.city))))
    }
    func testCountyOverviewHoldsCenterInPortraitAndLandscape() throws {
        let county = try XCTUnwrap(KernCountyBoundary.bundled)
        let overview = county.overview
        for viewport in [MKMapRect(x: 0, y: 0, width: overview.width, height: overview.width * 2),
                         MKMapRect(x: 0, y: 0, width: overview.width * 2, height: overview.height)] {
            let limits = county.panBounds(for: viewport)
            let dragged = MKMapPoint(x: county.bounds.maxX, y: county.bounds.minY)
            let center = county.constrainedCenter(dragged, in: limits)
            XCTAssertEqual(center.x, county.bounds.midX, accuracy: 1)
            XCTAssertEqual(center.y, county.bounds.midY, accuracy: 1)
        }
    }

    func testZoomedMapAllowsLocalPansAndStopsAtCountyLine() throws {
        let county = try XCTUnwrap(KernCountyBoundary.bundled)
        let viewport = MKMapRect(x: 0, y: 0, width: 12_000, height: 24_000)
        let limits = county.panBounds(for: viewport)
        let bakersfield = MKMapPoint(CLLocationCoordinate2D(latitude: 35.3733, longitude: -119.0187))
        let allowed = county.constrainedCenter(bakersfield, in: limits)
        XCTAssertEqual(allowed.x, bakersfield.x)
        XCTAssertEqual(allowed.y, bakersfield.y)

        // This point sits inside the bounding rectangle but across the stepped western line.
        let outside = MKMapPoint(CLLocationCoordinate2D(latitude: 35.08, longitude: -119.95))
        XCTAssertTrue(limits.contains(outside))
        XCTAssertFalse(county.contains(outside))
        let stopped = county.constrainedCenter(outside, in: limits)
        XCTAssertTrue(county.contains(stopped))
        XCTAssertTrue(limits.contains(stopped))
    }

    func testServiceSummaryKeepsEveryServiceAndHighlightsCrisis() {
        let summary = ServiceSummary(["inpatient", "substanceUse", "crisis", "youth"])
        XCTAssertEqual(summary.title, "Inpatient · Substance Use · Crisis · Youth")
        XCTAssertEqual(summary.primary, .crisis)
        XCTAssertEqual(ServiceSummary(["residential", "youth"]).primary, .residential)
        XCTAssertEqual(ServiceSummary(["unrecognized"]).title, "unrecognized")
        XCTAssertNil(ServiceSummary([]).primary)
    }

    func testCategoriesAndSearch() throws {
        let all = try facilities()
        XCTAssertEqual(FacilityQuery.results(all, search: "", category: .crisis, location: nil).map(\.id), ["shell-crisis"])
        XCTAssertEqual(FacilityQuery.results(all, search: "  DELANO  ", category: .substanceUse, location: nil).map(\.id), ["delano"])
        // Keep the example in the product tour in sync with the directory.
        XCTAssertEqual(FacilityQuery.results(all, search: "Wasco", category: nil, location: nil).count, 2)
        XCTAssertEqual(FacilityQuery.results(all, search: "Wasco", category: .youth, location: nil).map(\.name),
                       ["Clarvida Wasco Children"])
        XCTAssertEqual(FacilityQuery.results(all, search: "93555", category: nil, location: nil).map(\.id), ["ridgecrest"])
        XCTAssertEqual(FacilityQuery.results(all, search: "Mary K.", category: nil, location: nil).count, 2)
        XCTAssertTrue(FacilityQuery.results(all, search: "Delano", category: .inpatient, location: nil).isEmpty)
        XCTAssertTrue(FacilityQuery.results(all, search: "missing", category: nil, location: nil).isEmpty)
    }
    func testDistanceAndSorting() throws {
        let all = try facilities()
        let ridgecrest = try XCTUnwrap(all.first { $0.id == "ridgecrest" })
        let origin = CLLocation(latitude: ridgecrest.latitude, longitude: ridgecrest.longitude)
        XCTAssertEqual(ridgecrest.miles(from: origin), 0, accuracy: 0.00001)
        let sorted = FacilityQuery.results(all, search: "", category: nil, location: origin)
        XCTAssertEqual(sorted.first?.id, "ridgecrest")
        let miles = sorted.map { $0.miles(from: origin) }
        XCTAssertEqual(miles, miles.sorted())
        let bakersfield = try XCTUnwrap(all.first { $0.id == "central" })
        XCTAssertEqual(bakersfield.miles(from: origin), 78, accuracy: 3)
        let alphabetical = FacilityQuery.results(Array(all.reversed()), search: "", category: nil, location: nil)
        XCTAssertEqual(alphabetical.first?.city, "Bakersfield")
        XCTAssertEqual(alphabetical.last?.city, "Wasco")
    }
    func testSeedingIsIdempotentAndPersistent() throws {
        let container = try ModelContainer(for: Facility.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        try FacilityDataService.seedIfEmpty(context: container.mainContext)
        try FacilityDataService.seedIfEmpty(context: container.mainContext)
        XCTAssertEqual(try container.mainContext.fetchCount(FetchDescriptor<Facility>()), try records().count)
    }
    func testSeedCoordinatesAreInsideKernCountyPolygon() throws {
        let county = try XCTUnwrap(KernCountyBoundary.bundled)
        for facility in try facilities() {
            let point = MKMapPoint(facility.coordinate)
            XCTAssertTrue(county.contains(point), "\(facility.id) (\(facility.latitude), \(facility.longitude)) falls outside Kern County polygon")
        }
    }
    func testSeedAddressesAndZipCodesAreWellFormed() throws {
        let all = try facilities()
        for facility in all {
            XCTAssertFalse(facility.address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, "\(facility.id) missing address")
            XCTAssertTrue(facility.address.first?.isNumber == true, "\(facility.id) address should start with street number: \(facility.address)")
            XCTAssertFalse(facility.city.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, "\(facility.id) missing city")
            XCTAssertEqual(facility.zipCode.count, 5, "\(facility.id) ZIP must be 5 digits")
            XCTAssertTrue(facility.zipCode.allSatisfy(\.isNumber), "\(facility.id) ZIP must be numeric")
            XCTAssertTrue(["932", "933", "935"].contains(String(facility.zipCode.prefix(3))), "\(facility.id) ZIP \(facility.zipCode) outside Kern County prefixes")
        }
        let byID = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })
        let crisis = try XCTUnwrap(byID["shell-crisis"])
        let access = try XCTUnwrap(byID["shell-access"])
        XCTAssertEqual(crisis.fullAddress, access.fullAddress)
        XCTAssertEqual(crisis.latitude, access.latitude, accuracy: 0.00001)
        XCTAssertEqual(crisis.longitude, access.longitude, accuracy: 0.00001)
    }
    func testDirectionsURLRoutesToExactStreetAddress() throws {
        for facility in try facilities() {
            let url = try XCTUnwrap(facility.directionsURL, "\(facility.id) failed to build directions URL")
            let components = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
            XCTAssertEqual(components.scheme, "https")
            XCTAssertEqual(components.host, "maps.apple.com")
            let items = Dictionary(uniqueKeysWithValues: (components.queryItems ?? []).map { ($0.name, $0.value ?? "") })
            XCTAssertEqual(items["saddr"], "Current Location", "\(facility.id) must set saddr so Apple Maps starts a fresh route")
            XCTAssertEqual(items["daddr"], facility.fullAddress, "\(facility.id) must route to the exact displayed street address")
            XCTAssertEqual(items["dirflg"], "d")
            XCTAssertFalse((items["daddr"] ?? "").contains("\(facility.latitude)"), "\(facility.id) must not pass raw coordinates as daddr")
            XCTAssertFalse((items["daddr"] ?? "").contains("\(facility.longitude)"), "\(facility.id) must not pass raw coordinates as daddr")
        }
    }
    func testSeedUpgradesStaleCachedRecordsWithoutOverwritingNewerOnes() throws {
        let container = try ModelContainer(for: Facility.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = container.mainContext
        let current = try records()
        let mojaveSeed = try XCTUnwrap(current.first { $0.id == "mojave" })
        let centralSeed = try XCTUnwrap(current.first { $0.id == "central" })

        let staleDate = ISO8601DateFormatter().date(from: "2026-12-06T00:00:00Z")!
        let newerDate = ISO8601DateFormatter().date(from: "2026-12-10T00:00:00Z")!

        let staleMojave = FacilityRecord(
            id: mojaveSeed.id, name: mojaveSeed.name, serviceTypes: mojaveSeed.serviceTypes,
            address: mojaveSeed.address, city: mojaveSeed.city, zipCode: mojaveSeed.zipCode,
            latitude: 35.0575, longitude: -118.173, phone: mojaveSeed.phone,
            hours: mojaveSeed.hours, acceptsWalkIns: mojaveSeed.acceptsWalkIns,
            notes: mojaveSeed.notes, lastUpdated: staleDate
        )
        let newerCentral = FacilityRecord(
            id: centralSeed.id, name: "Updated Central Name", serviceTypes: centralSeed.serviceTypes,
            address: centralSeed.address, city: centralSeed.city, zipCode: centralSeed.zipCode,
            latitude: centralSeed.latitude, longitude: centralSeed.longitude, phone: centralSeed.phone,
            hours: centralSeed.hours, acceptsWalkIns: centralSeed.acceptsWalkIns,
            notes: centralSeed.notes, lastUpdated: newerDate
        )
        context.insert(Facility(record: staleMojave))
        context.insert(Facility(record: newerCentral))
        try context.save()

        try FacilityDataService.seedIfEmpty(context: context)

        let stored = Dictionary(uniqueKeysWithValues: try context.fetch(FetchDescriptor<Facility>()).map { ($0.id, $0) })
        XCTAssertEqual(stored.count, current.count)
        XCTAssertEqual(try XCTUnwrap(stored["mojave"]).latitude, mojaveSeed.latitude, accuracy: 0.000001)
        XCTAssertEqual(try XCTUnwrap(stored["mojave"]).longitude, mojaveSeed.longitude, accuracy: 0.000001)
        XCTAssertEqual(try XCTUnwrap(stored["central"]).name, "Updated Central Name")
    }
    func testFacilityPhoneNumbersAndCallURLs() throws {
        for facility in try facilities() {
            XCTAssertTrue(PhoneNumber.isValid(facility.phone), "\(facility.id) has invalid phone: \(facility.phone)")
            let url = try XCTUnwrap(facility.callURL, "\(facility.id) failed to build call URL")
            let components = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
            XCTAssertEqual(components.scheme, "tel")
            XCTAssertNil(components.host, "\(facility.id) tel URL should use RFC 3966 'tel:<digits>' without '//'")
            XCTAssertNil(components.query, "\(facility.id) tel URL must not contain query parameters")
            XCTAssertNil(components.fragment)
            XCTAssertEqual(components.path, PhoneNumber.digits(from: facility.phone))
            XCTAssertTrue([10, 11].contains(components.path.count), "\(facility.id) phone digits must be 10 or 11 digits")
            XCTAssertNotEqual(components.path, "18662664898", "\(facility.id) still references retired KernBHRS SUD line")
        }
    }
    func testCrisisHotlinesAreValidAndExcludeRetiredSUDLine() throws {
        let hotlines = CrisisHelpSheet.hotlines
        XCTAssertEqual(hotlines.map(\.id), ["988", "kernbhrs", "911"])
        let expected: [String: String] = [
            "988": "tel:988",
            "kernbhrs": "tel:18009915272",
            "911": "tel:911"
        ]
        for hotline in hotlines {
            let url = try XCTUnwrap(hotline.callURL, "Hotline \(hotline.id) failed to build call URL")
            XCTAssertEqual(url.absoluteString, expected[hotline.id])
            let components = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
            XCTAssertEqual(components.scheme, "tel")
            XCTAssertNil(components.host)
            XCTAssertNil(components.query)
            XCTAssertNotEqual(PhoneNumber.digits(from: hotline.number), "18662664898")
        }
    }
    func testInvalidPhoneNumbersAreRejected() throws {
        let invalidFacilityPhones = [
            "",
            "   ",
            "Call for info",
            "988",
            "911",
            "988?oai_link_source=model_response_hotline",
            "1-800-991-5272?tracking=1",
            "661-555-123",
            "2-800-991-5272",
            "061-824-5020",
            "161-824-5020",
            "661-124-5020",
            "911-824-5020",
            "661-411-5020",
            "999555020٣",
            "999555020²",
            "661-555-0199"
        ]
        for bad in invalidFacilityPhones {
            XCTAssertFalse(PhoneNumber.isValid(bad), "Expected invalid phone: \(bad)")
            XCTAssertNil(PhoneNumber.dialURL(for: bad), "Expected nil dialURL for: \(bad)")
        }
        XCTAssertNil(PhoneNumber.dialURL(for: "988?oai_link_source=model_response_hotline", allowShortCodes: true))
        XCTAssertNil(PhoneNumber.dialURL(for: "411", allowShortCodes: true))

        let valid = try XCTUnwrap(records().first)
        let badPhoneRecord = FacilityRecord(
            id: valid.id, name: valid.name, serviceTypes: valid.serviceTypes,
            address: valid.address, city: valid.city, zipCode: valid.zipCode,
            latitude: valid.latitude, longitude: valid.longitude, phone: "661-555-0199",
            hours: valid.hours, acceptsWalkIns: valid.acceptsWalkIns,
            notes: valid.notes, lastUpdated: valid.lastUpdated
        )
        XCTAssertThrowsError(try badPhoneRecord.validate())
    }
    func testZipRequiresFiveASCIIDigits() throws {
        let item = FacilityRecord(
            id: "1", name: "Center", serviceTypes: ["crisis"], address: "1 Test Way", city: "Ash",
            zipCode: "9331²", latitude: 35, longitude: -119, phone: "2223330000", hours: "",
            acceptsWalkIns: false, notes: "", lastUpdated: Date(timeIntervalSince1970: 1)
        )
        XCTAssertThrowsError(try item.validate())
    }

    func testInvalidSeedIsRejected() throws {
        XCTAssertThrowsError(try FacilityDataService.decode(Data("[]".utf8)))
        let data = try JSONEncoder().encode(records())
        XCTAssertThrowsError(try FacilityDataService.decode(data)) // Default date encoding violates ISO-8601 contract.
        let valid = try XCTUnwrap(records().first)
        let badZip = FacilityRecord(
            id: valid.id, name: valid.name, serviceTypes: valid.serviceTypes,
            address: valid.address, city: valid.city, zipCode: "9330",
            latitude: valid.latitude, longitude: valid.longitude, phone: valid.phone,
            hours: valid.hours, acceptsWalkIns: valid.acceptsWalkIns,
            notes: valid.notes, lastUpdated: valid.lastUpdated
        )
        XCTAssertThrowsError(try badZip.validate())
    }
    func testUnconfiguredRefreshPreservesCache() async throws {
        let container = try ModelContainer(for: Facility.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        try FacilityDataService.seedIfEmpty(context: container.mainContext)
        do { try await FacilityDataService.refresh(context: container.mainContext); XCTFail("Expected configuration error") }
        catch { XCTAssertTrue(error is DirectoryError) }
        XCTAssertEqual(try container.mainContext.fetchCount(FetchDescriptor<Facility>()), try records().count)
    }
}

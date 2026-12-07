import XCTest
import SwiftData
import CoreLocation
@testable import KernCareFinder

@MainActor final class KernCareFinderTests: XCTestCase {
    private func records() throws -> [FacilityRecord] { try FacilityDataService.loadSeed() }
    private func facilities() throws -> [Facility] { try records().map(Facility.init(record:)) }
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
    func testCategoriesAndSearch() throws {
        let all = try facilities()
        XCTAssertEqual(FacilityQuery.results(all, search: "", category: .crisis, location: nil).map(\.id), ["shell-crisis"])
        XCTAssertEqual(FacilityQuery.results(all, search: "  DELANO  ", category: .substanceUse, location: nil).map(\.id), ["delano"])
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
    func testInvalidSeedIsRejected() throws {
        XCTAssertThrowsError(try FacilityDataService.decode(Data("[]".utf8)))
        let data = try JSONEncoder().encode(records())
        XCTAssertThrowsError(try FacilityDataService.decode(data)) // Default date encoding violates ISO-8601 contract.
    }
    func testUnconfiguredRefreshPreservesCache() async throws {
        let container = try ModelContainer(for: Facility.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        try FacilityDataService.seedIfEmpty(context: container.mainContext)
        do { try await FacilityDataService.refresh(context: container.mainContext); XCTFail("Expected configuration error") }
        catch { XCTAssertTrue(error is DirectoryError) }
        XCTAssertEqual(try container.mainContext.fetchCount(FetchDescriptor<Facility>()), try records().count)
    }
}

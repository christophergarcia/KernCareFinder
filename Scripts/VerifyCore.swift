import Foundation
import CoreLocation
import SwiftData

@main struct VerifyCore {
    @MainActor static func main() async throws {
        let data = try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))
        let records = try FacilityDataService.decode(data)
        precondition((12...15).contains(records.count))
        let facilities = records.map(Facility.init(record:))
        precondition(FacilityQuery.results(facilities, search: " DELANO ", category: .substanceUse, location: nil).map(\.id) == ["delano"])
        precondition(FacilityQuery.results(facilities, search: "93555", category: nil, location: nil).map(\.id) == ["ridgecrest"])
        precondition(FacilityQuery.results(facilities, search: "", category: .crisis, location: nil).map(\.id) == ["shell-crisis"])
        let origin = CLLocation(latitude: 35.6424, longitude: -117.6815)
        let sorted = FacilityQuery.results(facilities, search: "", category: nil, location: origin)
        precondition(sorted.first?.id == "ridgecrest")
        precondition(sorted.map { $0.miles(from: origin) } == sorted.map { $0.miles(from: origin) }.sorted())
        let central = facilities.first { $0.id == "central" }!
        precondition(abs(central.miles(from: origin) - 78) < 3)
        for facility in facilities {
            let url = facility.directionsURL!
            let components = URLComponents(url: url, resolvingAgainstBaseURL: false)!
            let items = Dictionary(uniqueKeysWithValues: (components.queryItems ?? []).map { ($0.name, $0.value ?? "") })
            precondition(components.host == "maps.apple.com")
            precondition(items["saddr"] == "Current Location")
            precondition(items["daddr"] == facility.fullAddress)
            precondition(items["dirflg"] == "d")

            let callURL = facility.callURL!
            let callComponents = URLComponents(url: callURL, resolvingAgainstBaseURL: false)!
            precondition(callComponents.scheme == "tel")
            precondition(callComponents.host == nil)
            precondition(callComponents.query == nil)
            precondition(callComponents.path == PhoneNumber.digits(from: facility.phone))
        }
        let container = try ModelContainer(for: Facility.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = container.mainContext
        for record in records { context.insert(Facility(record: record)) }
        try context.save()
        try FacilityDataService.seedIfEmpty(context: context, records: records)
        let count = try context.fetchCount(FetchDescriptor<Facility>())
        precondition(count == records.count)
        precondition(FacilityDataService.resourceID.isEmpty, "Use a stub before testing a configured refresh")
        do {
            try await FacilityDataService.refresh(context: context)
            fatalError("Unconfigured refresh should fail")
        } catch DirectoryError.notConfigured { }
        let finalCount = try context.fetchCount(FetchDescriptor<Facility>())
        precondition(finalCount == records.count)
        print("PASS: \(records.count) records, search, categories, distance sorting, SwiftData persistence, idempotency, cache preservation")
        #if KERN_FUZZ
        try DirectoryFuzz.run()
        #endif
    }
}

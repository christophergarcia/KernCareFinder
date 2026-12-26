import CoreLocation
import Foundation
import SwiftData

/// SplitMix64 with bounded draws for repeatable input streams across Swift versions.
private struct Generator {
    var state: UInt64

    mutating func draw(_ bound: Int) -> Int {
        state &+= 0x9e3779b97f4a7c15
        var value = state
        value = (value ^ (value >> 30)) &* 0xbf58476d1ce4e5b9
        value = (value ^ (value >> 27)) &* 0x94d049bb133111eb
        return Int((value ^ (value >> 31)) % UInt64(bound))
    }

    mutating func pick<T>(_ values: [T]) -> T { values[draw(values.count)] }
}

@MainActor enum DirectoryFuzz {
    private static let storeSteps = 25

    private struct Failure: Error, CustomStringConvertible {
        let description: String
    }

    static func run() throws {
        let seedText = ProcessInfo.processInfo.environment["KERN_FUZZ_SEED"] ?? "20261224"
        guard let seed = UInt64(seedText) else { throw Failure(description: "Invalid KERN_FUZZ_SEED") }
        var rng = Generator(state: seed)
        var iteration = 0
        var stage = "phone"
        do {
            for _ in 0..<4_000 {
                iteration += 1
                try checkPhone(&rng)
            }
            stage = "record"
            for _ in 0..<4_000 {
                iteration += 1
                try checkRecord(&rng)
            }
            stage = "query"
            for _ in 0..<100 {
                var query = Query()
                for _ in 0..<20 {
                    iteration += 1
                    try query.step(&rng)
                }
            }
            stage = "store"
            try checkStore(&rng)
        } catch {
            let location = stage == "store" ? stage : "\(stage) case \(iteration)"
            FileHandle.standardError.write(Data("error: KERN_FUZZ_SEED=\(seed) Scripts/check-core.sh --fuzz, \(location): \(error)\n".utf8))
            exit(1)
        }
        print("PASS: \(iteration) randomized cases + \(storeSteps) SwiftData steps, KERN_FUZZ_SEED=\(seed)")
    }

    private static func checkPhone(_ rng: inout Generator) throws {
        let area = rng.pick([rng.draw(1000), 211, 200, 999])
        let exchange = rng.pick([rng.draw(1000), 411, 555, 678])
        let line = rng.pick([rng.draw(10000), 99, 100, 199, 200])
        let digits = String(format: "%03d%03d%04d", area, exchange, line)
        let prefix = rng.pick(["", "1", "2", ""])
        let short = rng.draw(2) == 0
        var raw = prefix + String(format: " (%03d) %03d-%04d ", area, exchange, line)
        var expected: String? = prefix != "2" && area >= 200 && area % 100 != 11 &&
            exchange >= 200 && exchange % 100 != 11 && !(exchange == 555 && (100...199).contains(line))
            ? "tel:\(prefix)\(digits)" : nil
        switch rng.draw(8) {
        case 0:
            raw = rng.pick(["988", "911", "411"])
            expected = short && raw != "411" ? "tel:\(raw)" : nil
        case 1:
            raw = digits.dropLast() + rng.pick(["", "x", "?", "²", "四", "٣"])
            expected = nil
        default: break
        }
        let actual = PhoneNumber.dialURL(for: raw, allowShortCodes: short)?.absoluteString
        guard actual == expected, PhoneNumber.isValid(raw, allowShortCodes: short) == (expected != nil) else {
            throw Failure(description: "raw=\(raw.debugDescription) short=\(short) expected=\(String(describing: expected)) got=\(String(describing: actual))")
        }
    }

    private static let cities = ["Ash", "Birch", "Cedar"]
    private static let names = ["Center 2", "Center 10"]

    private static func record(_ i: Int, version: Int = 1, latitude: Double = 35.1, longitude: Double = -119,
                               zip: String = "93200", service: String? = nil) -> FacilityRecord {
        FacilityRecord(id: String(i), name: names[i / 2 % 2], serviceTypes: [service ?? ServiceType.allCases[i % 6].rawValue],
                       address: "\(version) Test Way", city: cities[i / 4], zipCode: zip, latitude: latitude,
                       longitude: longitude, phone: "222-333-0000", hours: "", acceptsWalkIns: version % 2 == 0,
                       notes: "", lastUpdated: Date(timeIntervalSince1970: TimeInterval(version)))
    }

    private static func checkRecord(_ rng: inout Generator) throws {
        let lat = rng.pick([34.8, 34.8.nextDown, 35.81, 35.81.nextUp, .nan, 35.0, 35.5])
        let lon = rng.pick([-119.95, (-119.95).nextDown, -117.63, (-117.63).nextUp, -Double.infinity, -118.0, -119])
        let zip = rng.pick(["93200", " 93300\n", "9300", "9331²", "ABCDE", "93555"])
        let service = rng.pick(["crisis", "youth", "outpatient", "", "other"])
        let item = record(rng.draw(12), latitude: lat, longitude: lon, zip: zip, service: service)
        // Derive a separate stream so existing seed replays retain the same validation and query inputs.
        var display = Generator(state: rng.state)
        var services = [ServiceType]()
        for _ in 0..<display.draw(7) {
            let service = display.pick(ServiceType.allCases)
            if !services.contains(service) { services.append(service) }
        }
        let summary = ServiceSummary(services.map(\.rawValue))
        let expectedPrimary: ServiceType? = services.contains(.crisis) ? .crisis : services.first
        let titles = summary.title.isEmpty ? [] : summary.title.components(separatedBy: " · ")
        guard summary.primary == expectedPrimary, titles == services.map(\.title) else {
            throw Failure(description: "service labels for \(services) got \(summary)")
        }
        let expected = lat >= 34.8 && lat <= 35.81 && lon >= -119.95 && lon <= -117.63 &&
            ["93200", " 93300\n", "93555"].contains(zip) && ["crisis", "youth", "outpatient"].contains(service)
        let valid = (try? item.validate()) != nil
        guard valid == expected else { throw Failure(description: "expected valid=\(expected) for \(item)") }
    }

    /// Known natural order by city, then numeric name, then stable ID. Neighbors share coordinates.
    @MainActor private struct Query {
        let records: [FacilityRecord]
        let facilities: [Facility]
        var term = ""
        var category: ServiceType?
        var origin: CLLocation?

        init() {
            records = (0..<12).map { i in
                record(i, latitude: 35 + Double(i / 2) / 10, zip: "9320\(i % 4)")
            }
            facilities = records.map(Facility.init(record:))
        }

        mutating func step(_ rng: inout Generator) throws {
            switch rng.draw(4) {
            case 0: term = rng.pick(["", "ash", "ced", "93202", "2", "center 10", "no match"])
            case 1: category = rng.pick(ServiceType.allCases)
            case 2:
                let latitude = rng.draw(2) == 0 ? 35 : 35.025 + Double(rng.draw(7)) / 10
                origin = CLLocation(latitude: latitude, longitude: -119)
            default: category = nil; origin = nil
            }
            let mask = rng.draw(4096)
            let input = records.indices.filter { mask & (1 << $0) != 0 }
            var expected = input.filter { i in
                let item = records[i]
                let matches = term.isEmpty || item.city.lowercased().contains(term) ||
                    item.name.lowercased().contains(term) || item.zipCode.contains(term)
                return matches && (category == nil || item.serviceTypes.first == category?.rawValue)
            }
            var meters = [Double]()
            if let origin {
                // All fixtures share a meridian. A degree here spans about 110.94 km.
                // Core Location rounds differently depending on its internal distance cache.
                meters = records.map { abs($0.latitude - origin.coordinate.latitude) * 110_940 }
                expected.sort { meters[$0] < meters[$1] }
            }
            let actual = FacilityQuery.results(input.reversed().map { facilities[$0] }, search: "\n \(term) ",
                                               category: category, location: origin)
            guard actual.map(\.id) == expected.map({ records[$0].id }) else {
                throw Failure(description: "input=\(input) term=\(term) category=\(String(describing: category)) origin=\(String(describing: origin?.coordinate.latitude)) expected=\(expected) got=\(actual.map(\.id))")
            }
            if let origin {
                for (item, i) in zip(actual, expected) where abs(item.miles(from: origin) * 1609.344 - meters[i]) > max(0.001, meters[i] * 0.0002) {
                    throw Failure(description: "distance for \(records[i]) from \(origin.coordinate) expected \(meters[i]) m")
                }
            }
        }
    }

    private static func checkStore(_ rng: inout Generator) throws {
        let store = try ModelContainer(for: Facility.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        var latest = [String: FacilityRecord]()
        for step in 1...storeSteps {
            let item = record(rng.draw(12), version: rng.draw(5))
            let duplicate = step % 4 == 0
            let data = try encoder.encode(duplicate ? [item, item] : [item])
            do {
                let decoded = try FacilityDataService.decode(data)
                guard !duplicate else { throw Failure(description: "accepted duplicate \(item)") }
                try FacilityDataService.seedIfEmpty(context: ModelContext(store), records: decoded)
                if latest[item.id].map({ $0.lastUpdated < item.lastUpdated }) ?? true { latest[item.id] = item }
            } catch DirectoryError.invalidData where duplicate {}
            let fetched = try ModelContext(store).fetch(FetchDescriptor<Facility>())
            guard fetched.count == latest.count, fetched.allSatisfy({ row in
                let original = latest[row.id]
                return row.address == original?.address && row.lastUpdated == original?.lastUpdated &&
                    row.acceptsWalkIns == original?.acceptsWalkIns
            }) else { throw Failure(description: "store step \(step), duplicate=\(duplicate), \(item)") }
        }
    }
}

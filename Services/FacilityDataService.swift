import Foundation
import SwiftData

enum DirectoryError: LocalizedError {
    case missingSeed, invalidData, notConfigured, server
    var errorDescription: String? {
        switch self {
        case .missingSeed: return "The bundled directory could not be found."
        case .invalidData: return "The directory contains invalid records. Cached data is unchanged."
        case .notConfigured: return "Remote refresh is not configured yet. The bundled directory remains available offline."
        case .server: return "The directory server could not complete the refresh. Cached data is unchanged."
        }
    }
}

@MainActor enum FacilityDataService {
    // Set a vetted CHHS datastore resource ID and adapt CKANRecord to its published schema.
    static let resourceID = ""
    static let syncKey = "directory.lastSyncedDate"
    static func decode(_ data: Data) throws -> [FacilityRecord] {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let records = try decoder.decode([FacilityRecord].self, from: data)
        guard !records.isEmpty, Set(records.map(\.id)).count == records.count else { throw DirectoryError.invalidData }
        try records.forEach { try $0.validate() }
        return records
    }
    static func loadSeed(bundle: Bundle = .main) throws -> [FacilityRecord] {
        guard let url = bundle.url(forResource: "kern_facilities_seed", withExtension: "json") else { throw DirectoryError.missingSeed }
        return try decode(Data(contentsOf: url))
    }
    static func seedIfEmpty(context: ModelContext, records provided: [FacilityRecord]? = nil) throws {
        let records = try provided ?? loadSeed()
        let existing = try context.fetch(FetchDescriptor<Facility>())
        let byID = Dictionary(uniqueKeysWithValues: existing.map { ($0.id, $0) })
        var changed = false
        do {
            for record in records {
                if let facility = byID[record.id] {
                    if record.lastUpdated > facility.lastUpdated {
                        facility.update(from: record)
                        changed = true
                    }
                } else {
                    context.insert(Facility(record: record))
                    changed = true
                }
            }
            if changed { try context.save() }
        } catch { context.rollback(); throw error }
    }
    private struct Envelope: Decodable {
        let success: Bool
        let result: ResultPage?
    }
    private struct ResultPage: Decodable {
        let records: [CKANRecord]
        let total: Int
    }
    // Explicit adapter contract: county plus the normalized FacilityRecord fields.
    // CHHS datasets differ; configure and validate this adapter before enabling refresh.
    private struct CKANRecord: Decodable {
        let county: String
        let facility: FacilityRecord
        init(from decoder: Decoder) throws {
            let values = try decoder.container(keyedBy: Keys.self)
            county = try values.decode(String.self, forKey: .county)
            facility = try FacilityRecord(from: decoder)
        }
        enum Keys: String, CodingKey { case county }
    }
    static func refresh(context: ModelContext, session: URLSession = .shared, defaults: UserDefaults = .standard) async throws {
        guard !resourceID.isEmpty else { throw DirectoryError.notConfigured }
        var offset = 0
        var records: [FacilityRecord] = []
        repeat {
            try Task.checkCancellation()
            var url = URLComponents(string: "https://data.chhs.ca.gov/api/3/action/datastore_search")!
            url.queryItems = [URLQueryItem(name: "resource_id", value: resourceID),
                              URLQueryItem(name: "limit", value: "500"), URLQueryItem(name: "offset", value: String(offset))]
            var request = URLRequest(url: url.url!)
            request.timeoutInterval = 25
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else { throw DirectoryError.server }
            let decoder = JSONDecoder(); decoder.dateDecodingStrategy = .iso8601
            let envelope = try decoder.decode(Envelope.self, from: data)
            guard envelope.success, let page = envelope.result else { throw DirectoryError.server }
            records += page.records.filter { $0.county.trimmingCharacters(in: .whitespacesAndNewlines).caseInsensitiveCompare("Kern") == .orderedSame }.map(\.facility)
            offset += page.records.count
            if offset >= page.total { break }
            guard !page.records.isEmpty, offset < 100_000 else { throw DirectoryError.invalidData }
        } while true
        guard !records.isEmpty, Set(records.map(\.id)).count == records.count else { throw DirectoryError.invalidData }
        try records.forEach { try $0.validate() }
        try Task.checkCancellation()
        let existing = try context.fetch(FetchDescriptor<Facility>())
        let byID = Dictionary(uniqueKeysWithValues: existing.map { ($0.id, $0) })
        do {
            for record in records {
                if let facility = byID[record.id] {
                    if record.lastUpdated >= facility.lastUpdated { facility.update(from: record) }
                } else { context.insert(Facility(record: record)) }
            }
            try context.save()
            defaults.set(Date().timeIntervalSince1970, forKey: syncKey)
        } catch { context.rollback(); throw error }
    }
}

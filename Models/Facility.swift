import Foundation
import SwiftData
import CoreLocation

enum ServiceType: String, CaseIterable, Codable, Identifiable {
    case crisis, inpatient, residential, outpatient, substanceUse, youth
    var id: String { rawValue }
    var title: String {
        switch self {
        case .substanceUse: return "Substance Use"
        default: return rawValue.prefix(1).uppercased() + rawValue.dropFirst()
        }
    }
}

struct FacilityRecord: Codable {
    let id: String
    let name: String
    let serviceTypes: [String]
    let address: String
    let city: String
    let zipCode: String
    let latitude: Double
    let longitude: Double
    let phone: String
    let hours: String
    let acceptsWalkIns: Bool
    let notes: String
    let lastUpdated: Date

    func validate() throws {
        guard !id.isEmpty, !name.isEmpty, !address.isEmpty,
              (34.8...35.81).contains(latitude), (-119.95 ... -117.63).contains(longitude),
              !serviceTypes.isEmpty, serviceTypes.allSatisfy({ ServiceType(rawValue: $0) != nil })
        else { throw DirectoryError.invalidData }
    }
}

@Model final class Facility {
    @Attribute(.unique) var id: String
    var name: String
    var serviceTypes: [String]
    var address: String
    var city: String
    var zipCode: String
    var latitude: Double
    var longitude: Double
    var phone: String
    var hours: String
    var acceptsWalkIns: Bool
    var notes: String
    var lastUpdated: Date

    init(record: FacilityRecord) {
        id = record.id; name = record.name; serviceTypes = record.serviceTypes
        address = record.address; city = record.city; zipCode = record.zipCode
        latitude = record.latitude; longitude = record.longitude; phone = record.phone
        hours = record.hours; acceptsWalkIns = record.acceptsWalkIns
        notes = record.notes; lastUpdated = record.lastUpdated
    }
    func update(from record: FacilityRecord) {
        name = record.name; serviceTypes = record.serviceTypes; address = record.address
        city = record.city; zipCode = record.zipCode; latitude = record.latitude
        longitude = record.longitude; phone = record.phone; hours = record.hours
        acceptsWalkIns = record.acceptsWalkIns; notes = record.notes; lastUpdated = record.lastUpdated
    }
    var coordinate: CLLocationCoordinate2D { .init(latitude: latitude, longitude: longitude) }
    func miles(from location: CLLocation) -> Double {
        location.distance(from: CLLocation(latitude: latitude, longitude: longitude)) / 1609.344
    }
}

enum FacilityQuery {
    static func results(_ facilities: [Facility], search: String, category: ServiceType?, location: CLLocation?) -> [Facility] {
        let term = search.trimmingCharacters(in: .whitespacesAndNewlines)
        return facilities.filter { facility in
            (category == nil || facility.serviceTypes.contains(category!.rawValue)) &&
            (term.isEmpty || [facility.name, facility.city, facility.zipCode].contains { $0.localizedStandardContains(term) })
        }.sorted { lhs, rhs in
            if let location {
                let a = lhs.miles(from: location), b = rhs.miles(from: location)
                if a != b { return a < b }
            }
            let city = lhs.city.localizedStandardCompare(rhs.city)
            if city != .orderedSame { return city == .orderedAscending }
            let name = lhs.name.localizedStandardCompare(rhs.name)
            return name == .orderedSame ? lhs.id < rhs.id : name == .orderedAscending
        }
    }
}

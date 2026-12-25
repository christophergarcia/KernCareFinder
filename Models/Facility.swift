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

/// Keep the provider's service order and identify crisis listings even in mixed-service records.
struct ServiceSummary {
    let primary: ServiceType?
    let title: String

    init(_ types: [String]) {
        primary = types.contains(ServiceType.crisis.rawValue) ? .crisis : types.first.flatMap(ServiceType.init(rawValue:))
        title = types.map { ServiceType(rawValue: $0)?.title ?? $0 }.joined(separator: " · ")
    }
}

enum PhoneNumber {
    static let emergencyShortCodes: Set<String> = ["911", "988"]

    static func digits(from raw: String) -> String {
        raw.filter { $0.isASCII && $0.isNumber }
    }

    static func isValid(_ raw: String, allowShortCodes: Bool = false) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              trimmed.allSatisfy({ ($0.isASCII && $0.isNumber) || " -().".contains($0) })
        else { return false }

        let d = digits(from: trimmed)
        if allowShortCodes, emergencyShortCodes.contains(d) { return true }

        let tenDigits: String
        if d.count == 10 {
            tenDigits = d
        } else if d.count == 11, d.first == "1" {
            tenDigits = String(d.dropFirst())
        } else {
            return false
        }

        let chars = Array(tenDigits)
        guard let npaFirst = chars[0].wholeNumberValue, npaFirst >= 2,
              let nxxFirst = chars[3].wholeNumberValue, nxxFirst >= 2,
              !(chars[1] == "1" && chars[2] == "1"),
              !(chars[4] == "1" && chars[5] == "1")
        else { return false }

        if String(chars[3...5]) == "555",
           let line = Int(String(chars[6...9])), (100...199).contains(line) {
            return false
        }
        return true
    }

    static func dialURL(for raw: String, allowShortCodes: Bool = false) -> URL? {
        guard isValid(raw, allowShortCodes: allowShortCodes) else { return nil }
        var components = URLComponents()
        components.scheme = "tel"
        components.path = digits(from: raw)
        return components.url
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
        let trimmedAddress = address.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedCity = city.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedZip = zipCode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !trimmedAddress.isEmpty,
              !trimmedCity.isEmpty,
              trimmedZip.count == 5, trimmedZip.allSatisfy({ $0.isASCII && $0.isNumber }),
              PhoneNumber.isValid(phone),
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
    var fullAddress: String { "\(address), \(city), CA \(zipCode)" }
    var callURL: URL? { PhoneNumber.dialURL(for: phone) }
    var directionsURL: URL? {
        var components = URLComponents(string: "https://maps.apple.com/")
        components?.queryItems = [
            URLQueryItem(name: "saddr", value: "Current Location"),
            URLQueryItem(name: "daddr", value: fullAddress),
            URLQueryItem(name: "dirflg", value: "d")
        ]
        return components?.url
    }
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

#!/usr/bin/env swift
import Foundation
import MapKit

struct SeedRecord: Decodable {
    let id: String
    let name: String
    let address: String
    let city: String
    let zipCode: String
    let latitude: Double
    let longitude: Double
    var fullAddress: String { "\(address), \(city), CA \(zipCode)" }
    var streetNumber: String { address.split(separator: " ").first.map(String.init) ?? "" }
}

let seedPath = CommandLine.arguments.count > 1
    ? CommandLine.arguments[1]
    : "Resources/kern_facilities_seed.json"

let data = try Data(contentsOf: URL(fileURLWithPath: seedPath))
let records = try JSONDecoder().decode([SeedRecord].self, from: data)
let maxAllowedMeters: CLLocationDistance = 50

var failures: [String] = []

Task { @MainActor in
    for record in records {
        let req = MKLocalSearch.Request()
        req.naturalLanguageQuery = record.fullAddress
        let search = MKLocalSearch(request: req)
        do {
            let response = try await search.start()
            guard let item = response.mapItems.first else {
                failures.append("\(record.id): Apple Maps returned no results for '\(record.fullAddress)'")
                continue
            }
            let loc = item.location
            let seedLoc = CLLocation(latitude: record.latitude, longitude: record.longitude)
            let distance = seedLoc.distance(from: loc)
            let resolvedFull = item.address?.fullAddress ?? item.name ?? ""

            var recordErrors: [String] = []
            if distance > maxAllowedMeters {
                recordErrors.append(String(format: "coordinate off by %.0fm (max %.0fm)", distance, maxAllowedMeters))
            }
            if !resolvedFull.localizedCaseInsensitiveContains(record.streetNumber) {
                recordErrors.append("street number '\(record.streetNumber)' missing from '\(resolvedFull)'")
            }
            if !resolvedFull.localizedCaseInsensitiveContains(record.city) {
                recordErrors.append("city '\(record.city)' missing from '\(resolvedFull)'")
            }
            if !resolvedFull.contains(record.zipCode) {
                recordErrors.append("ZIP '\(record.zipCode)' missing from '\(resolvedFull)'")
            }

            if recordErrors.isEmpty {
                print(String(format: "PASS %-13@ | %3.0fm | %@", record.id, distance, resolvedFull.replacingOccurrences(of: "\n", with: ", ")))
            } else {
                let msg = "FAIL \(record.id): \(recordErrors.joined(separator: "; "))"
                print(msg)
                failures.append(msg)
            }
        } catch {
            let msg = "FAIL \(record.id): \(error.localizedDescription)"
            print(msg)
            failures.append(msg)
        }
        try? await Task.sleep(nanoseconds: 150_000_000)
    }

    if failures.isEmpty {
        print("\nALL \(records.count) FACILITIES VERIFIED ACCURATE IN APPLE MAPS (<= \(Int(maxAllowedMeters))m)")
        exit(0)
    } else {
        print("\nFAILED: \(failures.count) issue(s) found.")
        exit(1)
    }
}

CFRunLoopRun()

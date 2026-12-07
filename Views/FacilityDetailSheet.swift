import SwiftUI
import MapKit

struct FacilityDetailSheet: View {
    let facility: Facility
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Text(facility.name).font(.largeTitle.bold())
                    ServiceBadges(types: facility.serviceTypes)
                    Label("\(facility.address)\n\(facility.city), CA \(facility.zipCode)", systemImage: "mappin.and.ellipse").textSelection(.enabled)
                    Label(facility.hours, systemImage: "clock")
                    Label(facility.acceptsWalkIns ? "Walk-ins accepted · call to confirm" : "Walk-in availability unconfirmed · call first", systemImage: "figure.walk")
                    VStack(spacing: 12) {
                        Button { if let url = URL(string: "tel://" + facility.phone.filter { $0.isNumber }) { openURL(url) } } label: {
                            Label("Call \(facility.phone)", systemImage: "phone.fill").frame(maxWidth: .infinity, minHeight: 36)
                        }.buttonStyle(.borderedProminent)
                        Button {
                            var components = URLComponents(string: "https://maps.apple.com/")!
                            components.queryItems = [URLQueryItem(name: "daddr", value: "\(facility.latitude),\(facility.longitude)"), URLQueryItem(name: "dirflg", value: "d")]
                            if let url = components.url { openURL(url) }
                        } label: { Label("Directions", systemImage: "car.fill").frame(maxWidth: .infinity, minHeight: 36) }.buttonStyle(.bordered)
                    }
                    Text(facility.notes)
                    Text("Record updated \(facility.lastUpdated.formatted(date: .abbreviated, time: .omitted)). Coordinates are approximate; confirm the entrance before travel.")
                        .font(.caption).foregroundStyle(.secondary)
                }.padding(24)
            }.navigationTitle("Facility details").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }.tint(.teal)
    }
}

#Preview {
    if let records = try? FacilityDataService.loadSeed(), let record = records.first {
        FacilityDetailSheet(facility: Facility(record: record))
    } else {
        Text("Preview seed unavailable")
    }
}

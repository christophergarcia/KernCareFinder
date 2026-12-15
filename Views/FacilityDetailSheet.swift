import SwiftUI
import MapKit
import UIKit

struct FacilityDetailSheet: View {
    let facility: Facility
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var unavailableCallNumber: String?
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Text(facility.name).font(.largeTitle.bold())
                    ServiceBadges(types: facility.serviceTypes)
                    Label {
                        Text("\(facility.address)\n\(facility.city), CA \(facility.zipCode)").textSelection(.enabled)
                    } icon: {
                        Image(systemName: "mappin.and.ellipse").foregroundStyle(KernTheme.accentGreen)
                    }
                    Label {
                        Text(facility.hours)
                    } icon: {
                        Image(systemName: "clock").foregroundStyle(KernTheme.accentGreen)
                    }
                    Label {
                        Text(facility.acceptsWalkIns ? "Walk-ins accepted · call to confirm" : "Walk-in availability unconfirmed · call first")
                    } icon: {
                        Image(systemName: "figure.walk").foregroundStyle(KernTheme.accentGreen)
                    }
                    VStack(spacing: 12) {
                        Button {
                            guard let url = facility.callURL else {
                                unavailableCallNumber = facility.phone
                                return
                            }
                            openURL(url) { accepted in
                                if !accepted { unavailableCallNumber = facility.phone }
                            }
                        } label: {
                            Label("Call \(facility.phone)", systemImage: "phone.fill").frame(maxWidth: .infinity, minHeight: 36)
                        }.buttonStyle(.borderedProminent).tint(KernTheme.navy)
                            .accessibilityLabel("Call \(facility.name), \(facility.phone)")
                        Button {
                            if let url = facility.directionsURL { openURL(url) }
                        } label: { Label("Directions", systemImage: "car.fill").frame(maxWidth: .infinity, minHeight: 36) }
                            .buttonStyle(.bordered).tint(KernTheme.accentGreen)
                    }
                    Text(facility.notes)
                    Text("Record updated \(facility.lastUpdated.formatted(date: .abbreviated, time: .omitted)). Confirm suite or building entrance before travel.")
                        .font(.caption).foregroundStyle(.secondary)
                }.padding(24)
            }.navigationTitle("Facility details").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
                .alert("Calling unavailable on this device", isPresented: Binding(
                    get: { unavailableCallNumber != nil },
                    set: { if !$0 { unavailableCallNumber = nil } }
                )) {
                    if let number = unavailableCallNumber {
                        Button("Copy Number") { UIPasteboard.general.string = number }
                    }
                    Button("OK", role: .cancel) {}
                } message: {
                    if let number = unavailableCallNumber {
                        Text("Dial \(number) from a phone.")
                    }
                }
        }.tint(KernTheme.interactiveTint)
    }
}

#Preview {
    if let records = try? FacilityDataService.loadSeed(), let record = records.first {
        FacilityDetailSheet(facility: Facility(record: record))
    } else {
        Text("Preview seed unavailable")
    }
}

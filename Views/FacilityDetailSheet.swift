import SwiftUI

struct FacilityDetailSheet: View {
    let facility: Facility
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 8) {
                        ServiceLine(summary: ServiceSummary(facility.serviceTypes))
                        Text(facility.name)
                            .font(.system(.title, design: .rounded, weight: .bold))
                            .accessibilityAddTraits(.isHeader)
                        Text("\(facility.address)\n\(facility.city), CA \(facility.zipCode)")
                            .foregroundStyle(KernTheme.secondaryText)
                            .textSelection(.enabled)
                    }

                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 10) {
                            // The two labels can fit together even when the number needs more than half the row.
                            callButton.fixedSize(horizontal: true, vertical: false)
                            directionsButton
                        }
                        VStack(spacing: 10) {
                            callButton
                            directionsButton
                        }
                    }
                    .font(.subheadline.weight(.semibold))
                    .buttonBorderShape(.roundedRectangle(radius: 14))

                    Divider()
                    VStack(alignment: .leading, spacing: 16) {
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
                    }
                    Divider()

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Before you go").font(.headline).accessibilityAddTraits(.isHeader)
                        if !facility.notes.isEmpty { Text(facility.notes) }
                        Text("Record updated \(facility.lastUpdated.formatted(date: .abbreviated, time: .omitted)). Confirm suite or building entrance before travel.")
                            .font(.footnote)
                            .foregroundStyle(KernTheme.secondaryText)
                            .padding(.top, 4)
                    }
                }
                .frame(maxWidth: 540, alignment: .leading)
                .padding(20)
            }
            .navigationTitle("Facility details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .tint(KernTheme.interactiveTint)
    }

    private var callButton: some View {
        CallButton(name: facility.name, number: facility.phone, url: facility.callURL) {
            Label(facility.phone, systemImage: "phone.fill")
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(maxWidth: .infinity, minHeight: 34)
        }
        .buttonStyle(.borderedProminent)
        .tint(KernTheme.greenFill)
    }

    private var directionsButton: some View {
        Button {
            if let url = facility.directionsURL { openURL(url) }
        } label: {
            Label("Directions", systemImage: "arrow.triangle.turn.up.right.diamond.fill")
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 34)
        }
        .buttonStyle(.bordered)
    }
}

#Preview {
    if let records = try? FacilityDataService.loadSeed(), let record = records.first {
        FacilityDetailSheet(facility: Facility(record: record))
    } else {
        Text("Preview seed unavailable")
    }
}

import SwiftUI
import CoreLocation

struct FacilityListView: View {
    let facilities: [Facility]
    let location: CLLocation?
    @Binding var selected: Facility?
    var body: some View {
        List(facilities) { facility in
            Button { selected = facility } label: {
                VStack(alignment: .leading, spacing: 7) {
                    Text(facility.name).font(.headline).foregroundStyle(.primary)
                    Text("\(facility.city) · \(facility.zipCode)").font(.subheadline).foregroundStyle(.secondary)
                    ServiceBadges(types: facility.serviceTypes)
                    if let location {
                        Label {
                            Text(String(format: "%.1f miles away · straight-line", facility.miles(from: location)))
                        } icon: {
                            Image(systemName: "location.fill").foregroundStyle(KernTheme.accentGreen)
                        }
                        .font(.caption).foregroundStyle(.secondary)
                    }
                }.padding(.vertical, 6).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
            }.buttonStyle(.plain)
        }.listStyle(.plain)
    }
}

struct ServiceBadges: View {
    let types: [String]
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack { badges }
            VStack(alignment: .leading) { badges }
        }
    }
    private var badges: some View {
        ForEach(types, id: \.self) { type in
            let service = ServiceType(rawValue: type)
            let isCrisis = service == .crisis
            HStack(spacing: 4) {
                if let symbol = service?.symbolName {
                    Image(systemName: symbol).font(.caption2.weight(.semibold))
                }
                Text(service?.title ?? type).font(.caption.weight(.medium))
            }
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(isCrisis ? Color.red.opacity(0.12) : KernTheme.badgeBackground,
                        in: RoundedRectangle(cornerRadius: 6))
            .overlay {
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(isCrisis ? Color.red.opacity(0.32) : KernTheme.badgeBorder, lineWidth: 0.75)
            }
            .foregroundStyle(isCrisis ? Color.red : KernTheme.accentGreen)
        }
    }
}

#Preview { FacilityListView(facilities: [], location: nil, selected: .constant(nil)) }

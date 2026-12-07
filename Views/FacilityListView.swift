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
                    if let location { Text(String(format: "%.1f miles away · straight-line", facility.miles(from: location))).font(.caption).foregroundStyle(.secondary) }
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
            Text(ServiceType(rawValue: type)?.title ?? type).font(.caption.weight(.medium))
                .padding(.horizontal, 8).padding(.vertical, 4)
                .background(Color.teal.opacity(0.12), in: RoundedRectangle(cornerRadius: 6)).foregroundStyle(.primary)
        }
    }
}

#Preview { FacilityListView(facilities: [], location: nil, selected: .constant(nil)) }

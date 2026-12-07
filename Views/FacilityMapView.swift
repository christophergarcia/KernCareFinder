import SwiftUI
import MapKit

struct FacilityMapView: View {
    let facilities: [Facility]
    let showsUserLocation: Bool
    @Binding var selected: Facility?
    @State private var position: MapCameraPosition = .region(MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 35.3733, longitude: -119.0187),
        span: MKCoordinateSpan(latitudeDelta: 1.4, longitudeDelta: 2.4)))
    @State private var selectedID: String?
    var body: some View {
        Map(position: $position, selection: $selectedID) {
            if showsUserLocation { UserAnnotation() }
            ForEach(facilities) { facility in
                Marker(facility.name, systemImage: facility.serviceTypes.contains("crisis") ? "cross.case.fill" : "mappin", coordinate: facility.coordinate)
                    .tint(facility.serviceTypes.contains("crisis") ? .red : .teal).tag(facility.id)
            }
        }
        .mapControls { MapCompass(); MapScaleView() }
        .safeAreaInset(edge: .bottom) {
            Text("Approximate pins · switch to List for offline access")
                .font(.caption).padding(8).background(.regularMaterial, in: Capsule()).padding(8)
        }
        .onChange(of: selectedID) { _, id in
            if let id { selected = facilities.first { $0.id == id }; selectedID = nil }
        }
    }
}

#Preview { FacilityMapView(facilities: [], showsUserLocation: false, selected: .constant(nil)) }

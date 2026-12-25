import CoreLocation
import Observation

@MainActor @Observable final class LocationManager: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private(set) var location: CLLocation?
    private(set) var status: CLAuthorizationStatus = .notDetermined
    private(set) var message = "Location is optional. Results are sorted by city."
    override init() {
        super.init()
        guard !KernCareFinderApp.offlineTest else { return }
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
        status = manager.authorizationStatus
    }
    var authorized: Bool { status == .authorizedWhenInUse || status == .authorizedAlways }
    func request() {
        guard !KernCareFinderApp.offlineTest else { return }
        if status == .notDetermined { manager.requestWhenInUseAuthorization() }
        else if authorized { manager.requestLocation() }
    }
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            status = self.manager.authorizationStatus
            if authorized { self.manager.requestLocation() }
            else if status != .notDetermined {
                location = nil
                message = "Location unavailable. Results are sorted by city."
            }
        }
    }
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last, latest.horizontalAccuracy >= 0,
              abs(latest.timestamp.timeIntervalSinceNow) < 300 else { return }
        Task { @MainActor [weak self] in
            guard let self, authorized else { return }
            location = latest
            message = "Sorted by approximate straight-line distance."
        }
    }
    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor [weak self] in
            self?.location = nil
            self?.message = "Location unavailable. Results are sorted by city."
        }
    }
}

import CoreLocation
import Observation

/// One-shot location, only when the user taps. Never in the background, never stored except a pin the user saves.
@MainActor
@Observable
final class OneShotLocation: NSObject, CLLocationManagerDelegate {
    var last: CLLocation?
    var error: String?
    var busy = false
    private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
    }

    func request() {
        error = nil; busy = true
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .denied, .restricted: busy = false; error = "Location is off for Aller-Retour. Turn it on in Settings to use this."
        default: manager.requestLocation()
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ m: CLLocationManager) {
        Task { @MainActor in
            if self.busy, m.authorizationStatus != .notDetermined {
                if m.authorizationStatus == .denied || m.authorizationStatus == .restricted { self.busy = false; self.error = "Location is off for Aller-Retour." }
                else { m.requestLocation() }
            }
        }
    }

    nonisolated func locationManager(_ m: CLLocationManager, didUpdateLocations locs: [CLLocation]) {
        Task { @MainActor in self.last = locs.last; self.busy = false }
    }

    nonisolated func locationManager(_ m: CLLocationManager, didFailWithError e: Error) {
        Task { @MainActor in self.busy = false; self.error = "Couldn't get a fix. Try again near a window or outdoors." }
    }
}

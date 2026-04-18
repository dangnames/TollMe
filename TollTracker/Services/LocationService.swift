import CoreLocation
import Combine
import Foundation

protocol LocationServiceProtocol: AnyObject {
    var currentLocation: CLLocation? { get }
    var locationPublisher: PassthroughSubject<CLLocation, Never> { get }
    var geofenceEntryPublisher: PassthroughSubject<CLCircularRegion, Never> { get }
    var isTracking: Bool { get }
    func startTracking()
    func stopTracking()
    func registerGeofence(identifier: String, coordinate: CLLocationCoordinate2D, radius: CLLocationDistance)
    func removeGeofence(identifier: String)
    func removeAllGeofences()
}

final class LocationService: NSObject, LocationServiceProtocol, ObservableObject, CLLocationManagerDelegate {
    private let locationManager = CLLocationManager()

    @Published var currentLocation: CLLocation?
    let locationPublisher = PassthroughSubject<CLLocation, Never>()
    let geofenceEntryPublisher = PassthroughSubject<CLCircularRegion, Never>()

    @Published private(set) var isTracking = false
    @Published var authorizationStatus: CLAuthorizationStatus = .notDetermined

    private let speedThresholdMPH: Double = 10
    private var isHighAccuracy = false

    override init() {
        super.init()
        locationManager.delegate = self
        locationManager.allowsBackgroundLocationUpdates = true
        locationManager.pausesLocationUpdatesAutomatically = false
        locationManager.showsBackgroundLocationIndicator = true
        authorizationStatus = locationManager.authorizationStatus
    }

    func requestAlwaysAuthorization() {
        locationManager.requestAlwaysAuthorization()
    }

    func startTracking() {
        guard !isTracking else { return }
        isTracking = true
        locationManager.startMonitoringSignificantLocationChanges()
    }

    func stopTracking() {
        isTracking = false
        locationManager.stopMonitoringSignificantLocationChanges()
        locationManager.stopUpdatingLocation()
        isHighAccuracy = false
    }

    func registerGeofence(identifier: String, coordinate: CLLocationCoordinate2D, radius: CLLocationDistance) {
        guard CLLocationManager.isMonitoringAvailable(for: CLCircularRegion.self) else { return }
        let region = CLCircularRegion(center: coordinate, radius: min(radius, locationManager.maximumRegionMonitoringDistance), identifier: identifier)
        region.notifyOnEntry = true
        region.notifyOnExit = false
        locationManager.startMonitoring(for: region)
    }

    func removeGeofence(identifier: String) {
        for region in locationManager.monitoredRegions {
            if region.identifier == identifier {
                locationManager.stopMonitoring(for: region)
            }
        }
    }

    func removeAllGeofences() {
        for region in locationManager.monitoredRegions {
            locationManager.stopMonitoring(for: region)
        }
    }

    // MARK: - CLLocationManagerDelegate

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorizationStatus = manager.authorizationStatus
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        currentLocation = location
        locationPublisher.send(location)

        let speedMPH = max(0, location.speed) * 2.237
        if speedMPH > speedThresholdMPH && !isHighAccuracy {
            isHighAccuracy = true
            locationManager.desiredAccuracy = kCLLocationAccuracyBest
            locationManager.distanceFilter = 50
            locationManager.startUpdatingLocation()
        } else if speedMPH <= speedThresholdMPH && isHighAccuracy {
            isHighAccuracy = false
            locationManager.stopUpdatingLocation()
            locationManager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        }
    }

    func locationManager(_ manager: CLLocationManager, didEnterRegion region: CLRegion) {
        guard let circularRegion = region as? CLCircularRegion else { return }
        geofenceEntryPublisher.send(circularRegion)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        print("Location error: \(error.localizedDescription)")
    }
}

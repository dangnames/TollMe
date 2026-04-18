import CoreLocation
import Combine
import Foundation

final class MockLocationService: LocationServiceProtocol, ObservableObject {
    var currentLocation: CLLocation?
    let locationPublisher = PassthroughSubject<CLLocation, Never>()
    let geofenceEntryPublisher = PassthroughSubject<CLCircularRegion, Never>()
    @Published private(set) var isTracking = false

    private var simulationTimer: Timer?
    private var registeredRegions: [String: CLCircularRegion] = [:]
    private var routeIndex = 0

    // Simulated DFW commute route: Plano → Downtown Dallas via NTTA/DNT
    private let simulatedRoute: [(lat: Double, lon: Double, speed: Double)] = [
        (33.0800, -96.8100, 0),    // Start: Plano neighborhood
        (33.0750, -96.8050, 25),
        (33.0700, -96.8000, 45),
        (33.0620, -96.7980, 60),   // Approaching Spring Creek gantry
        (33.0580, -96.7960, 65),   // Near Spring Creek
        (33.0400, -96.7900, 65),
        (33.0200, -96.7850, 65),   // Approaching Parker Rd gantry
        (33.0150, -96.7830, 65),   // Near Parker Rd
        (32.9900, -96.7750, 70),
        (32.9700, -96.7700, 70),   // Approaching Bush Turnpike gantry
        (32.9650, -96.7680, 70),   // Near Bush Turnpike
        (32.9400, -96.7600, 65),
        (32.9200, -96.7550, 65),   // Approaching Keller Springs gantry
        (32.9150, -96.7530, 65),   // Near Keller Springs
        (32.8800, -96.7500, 60),
        (32.8500, -96.7480, 55),
        (32.8200, -96.7450, 50),
        (32.8000, -96.7400, 40),   // Arriving downtown
        (32.7850, -96.7350, 20),
        (32.7800, -96.7300, 0),    // End: Downtown Dallas
    ]

    func startTracking() {
        isTracking = true
        routeIndex = 0
        startSimulation()
    }

    func stopTracking() {
        isTracking = false
        simulationTimer?.invalidate()
        simulationTimer = nil
    }

    func registerGeofence(identifier: String, coordinate: CLLocationCoordinate2D, radius: CLLocationDistance) {
        let region = CLCircularRegion(center: coordinate, radius: radius, identifier: identifier)
        region.notifyOnEntry = true
        registeredRegions[identifier] = region
    }

    func removeGeofence(identifier: String) {
        registeredRegions.removeValue(forKey: identifier)
    }

    func removeAllGeofences() {
        registeredRegions.removeAll()
    }

    private func startSimulation() {
        simulationTimer = Timer.scheduledTimer(withTimeInterval: 3.0, repeats: true) { [weak self] _ in
            self?.simulateNextPoint()
        }
    }

    private func simulateNextPoint() {
        guard routeIndex < simulatedRoute.count else {
            stopTracking()
            return
        }

        let point = simulatedRoute[routeIndex]
        let coordinate = CLLocationCoordinate2D(latitude: point.lat, longitude: point.lon)
        let speedMS = point.speed / 2.237 // Convert MPH to m/s

        let location = CLLocation(
            coordinate: coordinate,
            altitude: 150,
            horizontalAccuracy: 10,
            verticalAccuracy: 10,
            course: 180,
            speed: speedMS,
            timestamp: Date()
        )

        currentLocation = location
        locationPublisher.send(location)

        // Check geofences
        for (_, region) in registeredRegions {
            if region.contains(coordinate) {
                geofenceEntryPublisher.send(region)
            }
        }

        routeIndex += 1
    }

    /// Seed the Core Data store with DFW toll gantries and register geofences
    static func seedDFWGantries(coreData: CoreDataStack) {
        for gantry in DFWSeedData.gantries {
            let entity = coreData.createGantry(
                id: gantry.id,
                name: gantry.name,
                latitude: gantry.latitude,
                longitude: gantry.longitude,
                tollTagPrice: gantry.tollTagPrice,
                priceSource: .api,
                geofenceRadius: 150
            )
            _ = entity
        }
    }
}

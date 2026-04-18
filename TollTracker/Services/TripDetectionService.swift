import CoreLocation
import Combine
import Foundation

final class TripDetectionService: ObservableObject {
    private let coreData: CoreDataStack
    private let locationService: LocationServiceProtocol
    private let tollDetectionService: TollDetectionService
    private var cancellables = Set<AnyCancellable>()

    /// Resolver invoked when a trip ends. Injected so tests can stub it.
    var tripEndedHandler: ((TripEntity) -> Void)?

    @Published var currentTrip: TripEntity?
    @Published var isOnTrip = false

    private var lastMovementDate: Date?
    private let idleTimeoutSeconds: TimeInterval = 300 // 5 minutes
    private var idleTimer: Timer?
    private let movementSpeedThresholdMPH: Double = 5

    // In-memory buffer of the active trip's waypoints. Flushed to Core Data
    // on trip end (and periodically during the trip for crash safety).
    private var activeWaypoints: [RouteWaypoint] = []
    private var lastWaypointDate: Date?
    private let waypointMinInterval: TimeInterval = 5 // seconds
    private let waypointMinDistance: CLLocationDistance = 25 // meters
    private var lastRecordedLocation: CLLocation?
    private let flushInterval = 30 // flush to Core Data every N waypoints

    init(
        coreData: CoreDataStack = .shared,
        locationService: LocationServiceProtocol,
        tollDetectionService: TollDetectionService
    ) {
        self.coreData = coreData
        self.locationService = locationService
        self.tollDetectionService = tollDetectionService
        setupBindings()
    }

    func start() {
        cancellables.removeAll()
        setupBindings()
    }

    func stop() {
        endCurrentTrip()
        cancellables.removeAll()
    }

    private func setupBindings() {
        locationService.locationPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] location in
                self?.handleLocationUpdate(location)
            }
            .store(in: &cancellables)
    }

    private func handleLocationUpdate(_ location: CLLocation) {
        let speedMPH = max(0, location.speed) * 2.237

        if speedMPH > movementSpeedThresholdMPH {
            lastMovementDate = Date()
            resetIdleTimer()

            if !isOnTrip {
                startNewTrip()
            }
        }

        if isOnTrip {
            recordWaypoint(from: location)
        }
    }

    private func recordWaypoint(from location: CLLocation) {
        // Filter out stale/invalid fixes.
        guard location.horizontalAccuracy >= 0, location.horizontalAccuracy < 100 else { return }

        let now = Date()
        if let last = lastWaypointDate, now.timeIntervalSince(last) < waypointMinInterval {
            return
        }
        if let lastLoc = lastRecordedLocation, location.distance(from: lastLoc) < waypointMinDistance {
            return
        }

        activeWaypoints.append(RouteWaypoint(location: location))
        lastWaypointDate = now
        lastRecordedLocation = location

        // Periodically persist so a crash mid-trip doesn't lose the whole route.
        if activeWaypoints.count % flushInterval == 0 {
            flushWaypointsToTrip()
        }
    }

    private func flushWaypointsToTrip() {
        guard let trip = currentTrip else { return }
        trip.waypoints = activeWaypoints
        coreData.save()
    }

    private func startNewTrip() {
        let trip = coreData.createTrip()
        currentTrip = trip
        isOnTrip = true
        activeWaypoints = []
        lastWaypointDate = nil
        lastRecordedLocation = nil
        tollDetectionService.setActiveTrip(trip)
    }

    private func endCurrentTrip() {
        guard let trip = currentTrip else { return }
        trip.endTime = Date()
        trip.waypoints = activeWaypoints
        coreData.save()

        let endedTrip = trip
        currentTrip = nil
        isOnTrip = false
        activeWaypoints = []
        lastRecordedLocation = nil
        lastWaypointDate = nil
        tollDetectionService.setActiveTrip(nil)
        idleTimer?.invalidate()
        idleTimer = nil

        tripEndedHandler?(endedTrip)
    }

    private func resetIdleTimer() {
        idleTimer?.invalidate()
        idleTimer = Timer.scheduledTimer(withTimeInterval: idleTimeoutSeconds, repeats: false) { [weak self] _ in
            DispatchQueue.main.async {
                self?.endCurrentTrip()
            }
        }
    }
}

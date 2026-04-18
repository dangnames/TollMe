import CoreLocation
import Combine
import Foundation

final class TollDetectionService: ObservableObject {
    private let coreData: CoreDataStack
    private let locationService: LocationServiceProtocol
    private let pricingAPI: TollPricingProvider
    private let notificationService: NotificationService
    private var cancellables = Set<AnyCancellable>()

    @Published var lastDetectedEvent: TollEventEntity?
    @Published var todayTotal: Decimal = 0

    private var activeTrip: TripEntity?
    private let geofenceRadiusMiles: Double = 50
    private var registeredGantryIds = Set<String>()

    init(
        coreData: CoreDataStack = .shared,
        locationService: LocationServiceProtocol,
        pricingAPI: TollPricingProvider = TollGuruAPI(),
        notificationService: NotificationService = .shared
    ) {
        self.coreData = coreData
        self.locationService = locationService
        self.pricingAPI = pricingAPI
        self.notificationService = notificationService

        setupBindings()
        refreshTodayTotal()
    }

    func start() {
        locationService.startTracking()
        loadNearbyGeofences()
    }

    func stop() {
        locationService.stopTracking()
    }

    func setActiveTrip(_ trip: TripEntity?) {
        activeTrip = trip
    }

    private func setupBindings() {
        locationService.geofenceEntryPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] region in
                self?.handleGeofenceEntry(region)
            }
            .store(in: &cancellables)

        locationService.locationPublisher
            .throttle(for: .seconds(60), scheduler: DispatchQueue.main, latest: true)
            .sink { [weak self] location in
                self?.updateNearbyGeofences(for: location)
            }
            .store(in: &cancellables)
    }

    private func handleGeofenceEntry(_ region: CLCircularRegion) {
        guard let gantryId = UUID(uuidString: region.identifier) else { return }

        if let gantry = coreData.fetchGantry(byId: gantryId) {
            logTollEvent(gantry: gantry, price: gantry.price)
        } else {
            Task {
                await fetchAndLogToll(
                    latitude: region.center.latitude,
                    longitude: region.center.longitude,
                    gantryId: gantryId
                )
            }
        }
    }

    private func fetchAndLogToll(latitude: Double, longitude: Double, gantryId: UUID) async {
        do {
            let result = try await pricingAPI.fetchTollPrice(latitude: latitude, longitude: longitude)
            await MainActor.run {
                let gantry = coreData.createGantry(
                    id: gantryId,
                    name: result.name,
                    latitude: latitude,
                    longitude: longitude,
                    tollTagPrice: result.tollTagPrice,
                    priceSource: .api
                )
                logTollEvent(gantry: gantry, price: result.tollTagPrice)
            }
        } catch {
            print("Failed to fetch toll price: \(error.localizedDescription)")
            await MainActor.run {
                let gantry = coreData.createGantry(
                    id: gantryId,
                    name: "Unknown Toll",
                    latitude: latitude,
                    longitude: longitude,
                    tollTagPrice: 0,
                    priceSource: .api
                )
                logTollEvent(gantry: gantry, price: 0)
            }
        }
    }

    private func logTollEvent(gantry: TollGantryEntity, price: Decimal) {
        let event = coreData.createEvent(
            gantry: gantry,
            price: price,
            trip: activeTrip
        )
        lastDetectedEvent = event
        refreshTodayTotal()

        notificationService.sendTollDetected(
            gantryName: gantry.displayName,
            price: price,
            dailyTotal: todayTotal
        )
    }

    func refreshTodayTotal() {
        let events = coreData.fetchEvents(for: Date())
        todayTotal = events.reduce(Decimal.zero) { $0 + $1.priceValue }
    }

    /// Called by services outside this class (notably `TripTollResolver`)
    /// when they create toll events, so UI bound to `lastDetectedEvent`
    /// refreshes.
    @MainActor
    func reportExternalEvent(_ event: TollEventEntity) {
        lastDetectedEvent = event
        refreshTodayTotal()
    }

    private func loadNearbyGeofences() {
        let gantries = coreData.fetchAllGantries()
        for gantry in gantries {
            registerGeofence(for: gantry)
        }
    }

    private func updateNearbyGeofences(for location: CLLocation) {
        let gantries = coreData.fetchAllGantries()
        let radiusMeters = geofenceRadiusMiles * 1609.34

        locationService.removeAllGeofences()
        registeredGantryIds.removeAll()

        for gantry in gantries {
            let gantryLocation = CLLocation(latitude: gantry.latitude, longitude: gantry.longitude)
            if location.distance(from: gantryLocation) <= radiusMeters {
                registerGeofence(for: gantry)
            }
        }
    }

    private func registerGeofence(for gantry: TollGantryEntity) {
        guard let id = gantry.id else { return }
        let idString = id.uuidString
        guard !registeredGantryIds.contains(idString) else { return }

        locationService.registerGeofence(
            identifier: idString,
            coordinate: CLLocationCoordinate2D(latitude: gantry.latitude, longitude: gantry.longitude),
            radius: gantry.geofenceRadius
        )
        registeredGantryIds.insert(idString)
    }
}

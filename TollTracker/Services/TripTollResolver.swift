import CoreData
import Foundation

/// Post-trip toll identifier. Takes an ended trip's recorded GPS trace, asks
/// the pricing API which tolls the driver crossed, and writes matching
/// `TollEventEntity` records linked to the trip.
///
/// This is the primary detection mechanism — it's what makes toll tracking
/// work nationwide without shipping a gantry database in the app. The
/// geofence-based path in `TollDetectionService` is retained only for
/// real-time notifications against gantries we happen to know about.
final class TripTollResolver: ObservableObject {
    private let coreData: CoreDataStack
    private let pricingAPI: TollPricingProvider
    private let tollDetectionService: TollDetectionService

    /// Gantry matching radius when deduping against existing records.
    /// TollGuru's reported coordinates vary slightly from our seed data, so
    /// we snap anything within this distance to the existing gantry.
    private let gantryMatchRadiusMeters: Double = 250

    init(
        coreData: CoreDataStack = .shared,
        pricingAPI: TollPricingProvider,
        tollDetectionService: TollDetectionService
    ) {
        self.coreData = coreData
        self.pricingAPI = pricingAPI
        self.tollDetectionService = tollDetectionService
    }

    /// Resolves a freshly-ended trip. No-ops if the trip already has toll
    /// events logged (e.g. from real-time geofence detection) — call
    /// `rescan(trip:)` to force a re-analysis.
    func resolveIfNeeded(trip: TripEntity) async {
        if trip.tollCount > 0 { return }
        await resolve(trip: trip, replaceExisting: false)
    }

    /// Forces a re-scan: deletes any prior events on the trip and re-queries
    /// the API. Used by the "Re-scan for tolls" action in the trip detail
    /// view, and after the user supplies an API key for the first time.
    func rescan(trip: TripEntity) async {
        await resolve(trip: trip, replaceExisting: true)
    }

    // MARK: - Core resolution

    private func resolve(trip: TripEntity, replaceExisting: Bool) async {
        let waypoints = trip.waypoints
        guard !waypoints.isEmpty else {
            print("TripTollResolver: skipping trip \(trip.id?.uuidString ?? "?") — no waypoints")
            return
        }

        let resolved: [ResolvedRouteToll]
        do {
            resolved = try await pricingAPI.fetchTollsForRoute(waypoints: waypoints)
        } catch {
            print("TripTollResolver: API call failed: \(error.localizedDescription)")
            return
        }

        await MainActor.run {
            self.writeResults(resolved, to: trip, replaceExisting: replaceExisting)
        }
    }

    @MainActor
    private func writeResults(_ tolls: [ResolvedRouteToll], to trip: TripEntity, replaceExisting: Bool) {
        if replaceExisting, let events = trip.events as? Set<TollEventEntity> {
            for event in events {
                coreData.viewContext.delete(event)
            }
        }

        var lastEvent: TollEventEntity?
        for resolved in tolls {
            let gantry = findOrCreateGantry(for: resolved)
            let event = coreData.createEvent(
                gantry: gantry,
                price: resolved.tagPrice,
                trip: trip
            )
            // Prefer the API-reported crossing time so events show up on the
            // correct day in the dashboard. Fall back to save-time otherwise.
            if let crossedAt = resolved.crossedAt {
                event.timestamp = crossedAt
            }
            lastEvent = event
        }

        coreData.save()

        // Drive the dashboard refresh + today-total update.
        if let lastEvent {
            tollDetectionService.reportExternalEvent(lastEvent)
        } else {
            tollDetectionService.refreshTodayTotal()
        }
    }

    private func findOrCreateGantry(for resolved: ResolvedRouteToll) -> TollGantryEntity {
        if let existing = coreData.fetchGantry(
            nearLatitude: resolved.latitude,
            longitude: resolved.longitude,
            radius: gantryMatchRadiusMeters
        ) {
            // Update price if we now have a non-zero value and the existing
            // record is still at the seed default. Never overwrite a user
            // correction.
            if existing.priceSource != .userCorrected,
               resolved.tagPrice > 0,
               existing.price != resolved.tagPrice {
                existing.tollTagPrice = resolved.tagPrice as NSDecimalNumber
                existing.priceSourceRaw = PriceSource.api.rawValue
                existing.lastUpdated = Date()
            }
            return existing
        }

        return coreData.createGantry(
            name: resolved.name,
            latitude: resolved.latitude,
            longitude: resolved.longitude,
            tollTagPrice: resolved.tagPrice,
            priceSource: .api
        )
    }
}

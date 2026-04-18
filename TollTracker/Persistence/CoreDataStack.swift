import CoreData
import Foundation

final class CoreDataStack: ObservableObject {
    static let shared = CoreDataStack()

    let container: NSPersistentContainer

    var viewContext: NSManagedObjectContext {
        container.viewContext
    }

    private init(inMemory: Bool = false) {
        container = NSPersistentContainer(name: "TollTracker")
        if inMemory {
            container.persistentStoreDescriptions.first?.url = URL(fileURLWithPath: "/dev/null")
        }
        container.loadPersistentStores { _, error in
            if let error {
                fatalError("Core Data failed to load: \(error.localizedDescription)")
            }
        }
        container.viewContext.automaticallyMergesChangesFromParent = true
        container.viewContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
    }

    static func preview() -> CoreDataStack {
        let stack = CoreDataStack(inMemory: true)
        return stack
    }

    func save() {
        let context = viewContext
        guard context.hasChanges else { return }
        do {
            try context.save()
        } catch {
            print("Core Data save error: \(error.localizedDescription)")
        }
    }

    func newBackgroundContext() -> NSManagedObjectContext {
        container.newBackgroundContext()
    }

    // MARK: - TollGantry Helpers

    func fetchGantry(byId id: UUID) -> TollGantryEntity? {
        let request: NSFetchRequest<TollGantryEntity> = TollGantryEntity.fetchRequest()
        request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
        request.fetchLimit = 1
        return try? viewContext.fetch(request).first
    }

    func fetchGantry(nearLatitude lat: Double, longitude lon: Double, radius: Double = 150) -> TollGantryEntity? {
        let request: NSFetchRequest<TollGantryEntity> = TollGantryEntity.fetchRequest()
        let latDelta = radius / 111_000
        let lonDelta = radius / (111_000 * cos(lat * .pi / 180))
        request.predicate = NSPredicate(
            format: "latitude BETWEEN {%lf, %lf} AND longitude BETWEEN {%lf, %lf}",
            lat - latDelta, lat + latDelta,
            lon - lonDelta, lon + lonDelta
        )
        request.fetchLimit = 1
        return try? viewContext.fetch(request).first
    }

    func fetchAllGantries() -> [TollGantryEntity] {
        let request: NSFetchRequest<TollGantryEntity> = TollGantryEntity.fetchRequest()
        return (try? viewContext.fetch(request)) ?? []
    }

    func createGantry(
        id: UUID = UUID(),
        name: String,
        latitude: Double,
        longitude: Double,
        tollTagPrice: Decimal,
        priceSource: PriceSource = .api,
        geofenceRadius: Double = 150
    ) -> TollGantryEntity {
        let gantry = TollGantryEntity(context: viewContext)
        gantry.id = id
        gantry.name = name
        gantry.latitude = latitude
        gantry.longitude = longitude
        gantry.tollTagPrice = tollTagPrice as NSDecimalNumber
        gantry.priceSourceRaw = priceSource.rawValue
        gantry.lastUpdated = Date()
        gantry.geofenceRadius = geofenceRadius
        save()
        return gantry
    }

    // MARK: - TollEvent Helpers

    func fetchEvents(for date: Date) -> [TollEventEntity] {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: date)
        let end = calendar.date(byAdding: .day, value: 1, to: start)!
        let request: NSFetchRequest<TollEventEntity> = TollEventEntity.fetchRequest()
        request.predicate = NSPredicate(format: "timestamp >= %@ AND timestamp < %@", start as NSDate, end as NSDate)
        request.sortDescriptors = [NSSortDescriptor(keyPath: \TollEventEntity.timestamp, ascending: false)]
        return (try? viewContext.fetch(request)) ?? []
    }

    func fetchEvents(from startDate: Date, to endDate: Date) -> [TollEventEntity] {
        let request: NSFetchRequest<TollEventEntity> = TollEventEntity.fetchRequest()
        request.predicate = NSPredicate(format: "timestamp >= %@ AND timestamp < %@", startDate as NSDate, endDate as NSDate)
        request.sortDescriptors = [NSSortDescriptor(keyPath: \TollEventEntity.timestamp, ascending: false)]
        return (try? viewContext.fetch(request)) ?? []
    }

    func createEvent(gantry: TollGantryEntity, price: Decimal, trip: TripEntity? = nil, isBusiness: Bool = false) -> TollEventEntity {
        let event = TollEventEntity(context: viewContext)
        event.id = UUID()
        event.timestamp = Date()
        event.price = price as NSDecimalNumber
        event.gantry = gantry
        event.trip = trip
        event.isBusiness = isBusiness
        save()
        return event
    }

    // MARK: - Trip Helpers

    func fetchTrips(from startDate: Date? = nil, to endDate: Date? = nil) -> [TripEntity] {
        let request: NSFetchRequest<TripEntity> = TripEntity.fetchRequest()
        var predicates: [NSPredicate] = []
        if let startDate {
            predicates.append(NSPredicate(format: "startTime >= %@", startDate as NSDate))
        }
        if let endDate {
            predicates.append(NSPredicate(format: "startTime < %@", endDate as NSDate))
        }
        if !predicates.isEmpty {
            request.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: predicates)
        }
        request.sortDescriptors = [NSSortDescriptor(keyPath: \TripEntity.startTime, ascending: false)]
        return (try? viewContext.fetch(request)) ?? []
    }

    func createTrip() -> TripEntity {
        let trip = TripEntity(context: viewContext)
        trip.id = UUID()
        trip.startTime = Date()
        trip.isBusiness = false
        save()
        return trip
    }

    // MARK: - UserCorrection Helpers

    func createCorrection(gantry: TollGantryEntity, correctedPrice: Decimal) -> UserCorrectionEntity {
        let correction = UserCorrectionEntity(context: viewContext)
        correction.id = UUID()
        correction.correctedPrice = correctedPrice as NSDecimalNumber
        correction.submittedAt = Date()
        correction.gantry = gantry

        gantry.tollTagPrice = correctedPrice as NSDecimalNumber
        gantry.priceSourceRaw = PriceSource.userCorrected.rawValue
        gantry.lastUpdated = Date()

        save()
        return correction
    }
}

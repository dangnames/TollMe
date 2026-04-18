import CoreData
import Foundation

@objc(TripEntity)
public class TripEntity: NSManagedObject {
    @NSManaged public var id: UUID?
    @NSManaged public var startTime: Date?
    @NSManaged public var endTime: Date?
    @NSManaged public var routePolyline: Data?
    @NSManaged public var isBusiness: Bool
    @NSManaged public var events: NSSet?

    var totalTolls: Decimal {
        guard let events = events as? Set<TollEventEntity> else { return 0 }
        return events.reduce(Decimal.zero) { $0 + ($1.price?.decimalValue ?? 0) }
    }

    var eventArray: [TollEventEntity] {
        let set = events as? Set<TollEventEntity> ?? []
        return set.sorted { ($0.timestamp ?? .distantPast) < ($1.timestamp ?? .distantPast) }
    }

    var tollCount: Int {
        (events as? Set<TollEventEntity>)?.count ?? 0
    }
}

extension TripEntity {
    @nonobjc public class func fetchRequest() -> NSFetchRequest<TripEntity> {
        NSFetchRequest<TripEntity>(entityName: "Trip")
    }

    @objc(addEventsObject:)
    @NSManaged public func addToEvents(_ value: TollEventEntity)
}

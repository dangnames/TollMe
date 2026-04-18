import CoreData
import Foundation

@objc(TollGantryEntity)
public class TollGantryEntity: NSManagedObject {
    @NSManaged public var id: UUID?
    @NSManaged public var latitude: Double
    @NSManaged public var longitude: Double
    @NSManaged public var name: String?
    @NSManaged public var tollTagPrice: NSDecimalNumber?
    @NSManaged public var priceSourceRaw: String?
    @NSManaged public var lastUpdated: Date?
    @NSManaged public var geofenceRadius: Double
    @NSManaged public var events: NSSet?
    @NSManaged public var corrections: NSSet?

    var priceSource: PriceSource {
        get { PriceSource(rawValue: priceSourceRaw ?? "api") ?? .api }
        set { priceSourceRaw = newValue.rawValue }
    }

    var price: Decimal {
        tollTagPrice?.decimalValue ?? 0
    }

    var displayName: String {
        name ?? "Unknown Toll"
    }
}

extension TollGantryEntity {
    @nonobjc public class func fetchRequest() -> NSFetchRequest<TollGantryEntity> {
        NSFetchRequest<TollGantryEntity>(entityName: "TollGantry")
    }

    @objc(addEventsObject:)
    @NSManaged public func addToEvents(_ value: TollEventEntity)

    @objc(addCorrectionsObject:)
    @NSManaged public func addToCorrections(_ value: UserCorrectionEntity)
}

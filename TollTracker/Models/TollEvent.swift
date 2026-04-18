import CoreData
import Foundation

@objc(TollEventEntity)
public class TollEventEntity: NSManagedObject {
    @NSManaged public var id: UUID?
    @NSManaged public var timestamp: Date?
    @NSManaged public var price: NSDecimalNumber?
    @NSManaged public var isBusiness: Bool
    @NSManaged public var gantry: TollGantryEntity?
    @NSManaged public var trip: TripEntity?

    var priceValue: Decimal {
        price?.decimalValue ?? 0
    }

    var gantryName: String {
        gantry?.displayName ?? "Unknown Toll"
    }
}

extension TollEventEntity {
    @nonobjc public class func fetchRequest() -> NSFetchRequest<TollEventEntity> {
        NSFetchRequest<TollEventEntity>(entityName: "TollEvent")
    }
}

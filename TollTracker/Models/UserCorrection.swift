import CoreData
import Foundation

@objc(UserCorrectionEntity)
public class UserCorrectionEntity: NSManagedObject {
    @NSManaged public var id: UUID?
    @NSManaged public var correctedPrice: NSDecimalNumber?
    @NSManaged public var submittedAt: Date?
    @NSManaged public var gantry: TollGantryEntity?
}

extension UserCorrectionEntity {
    @nonobjc public class func fetchRequest() -> NSFetchRequest<UserCorrectionEntity> {
        NSFetchRequest<UserCorrectionEntity>(entityName: "UserCorrection")
    }
}

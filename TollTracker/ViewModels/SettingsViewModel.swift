import Foundation
import CoreData
import Combine

final class SettingsViewModel: ObservableObject {
    @Published var hasCompletedOnboarding: Bool {
        didSet { UserDefaults.standard.set(hasCompletedOnboarding, forKey: "hasCompletedOnboarding") }
    }
    @Published var useMockLocation: Bool {
        didSet { UserDefaults.standard.set(useMockLocation, forKey: "useMockLocation") }
    }
    @Published var commutesTolls: Bool {
        didSet { UserDefaults.standard.set(commutesTolls, forKey: "commutesTolls") }
    }
    @Published var tollGuruAPIKey: String {
        didSet { TollGuruAPIKeyStore.setKey(tollGuruAPIKey) }
    }

    init() {
        self.hasCompletedOnboarding = UserDefaults.standard.bool(forKey: "hasCompletedOnboarding")
        self.useMockLocation = UserDefaults.standard.bool(forKey: "useMockLocation")
        self.commutesTolls = UserDefaults.standard.bool(forKey: "commutesTolls")
        self.tollGuruAPIKey = TollGuruAPIKeyStore.currentKey()
    }

    func resetAllData() {
        let coreData = CoreDataStack.shared
        let context = coreData.viewContext

        let entityNames = ["TollEvent", "Trip", "UserCorrection", "TollGantry"]
        for name in entityNames {
            let request = NSFetchRequest<NSFetchRequestResult>(entityName: name)
            let deleteRequest = NSBatchDeleteRequest(fetchRequest: request)
            try? context.execute(deleteRequest)
        }
        coreData.save()
    }
}

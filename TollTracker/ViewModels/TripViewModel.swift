import Foundation
import Combine

final class TripViewModel: ObservableObject {
    private let coreData: CoreDataStack

    @Published var trips: [TripEntity] = []
    @Published var businessTrips: [TripEntity] = []
    @Published var personalTrips: [TripEntity] = []

    init(coreData: CoreDataStack = .shared) {
        self.coreData = coreData
    }

    func refresh() {
        let allTrips = coreData.fetchTrips()
        trips = allTrips
        businessTrips = allTrips.filter { $0.isBusiness }
        personalTrips = allTrips.filter { !$0.isBusiness }
    }

    func toggleBusiness(trip: TripEntity) {
        trip.isBusiness.toggle()
        // Also update all associated events
        if let events = trip.events as? Set<TollEventEntity> {
            for event in events {
                event.isBusiness = trip.isBusiness
            }
        }
        coreData.save()
        refresh()
    }

    func formatPrice(_ price: Decimal) -> String {
        DashboardViewModel.priceFormatter.string(from: price as NSDecimalNumber) ?? "$0.00"
    }

    func formatDate(_ date: Date?) -> String {
        guard let date else { return "—" }
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }

    func formatDuration(start: Date?, end: Date?) -> String {
        guard let start, let end else { return "In progress" }
        let interval = end.timeIntervalSince(start)
        let minutes = Int(interval) / 60
        if minutes < 60 {
            return "\(minutes) min"
        }
        let hours = minutes / 60
        let remainingMinutes = minutes % 60
        return "\(hours)h \(remainingMinutes)m"
    }
}

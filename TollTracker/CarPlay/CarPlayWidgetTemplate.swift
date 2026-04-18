import CarPlay
import Foundation

final class CarPlayWidgetTemplate {
    private let coreData = CoreDataStack.shared
    private let priceFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .currency
        f.currencyCode = "USD"
        return f
    }()

    func buildTemplate() -> CPInformationTemplate {
        let todayTotal = calculateTodayTotal()
        let weekTotal = calculateWeekTotal()
        let lastToll = fetchLastToll()

        var items: [CPInformationItem] = []

        // Today's total — primary, large
        items.append(CPInformationItem(
            title: "Today",
            detail: formatPrice(todayTotal)
        ))

        // Week total
        items.append(CPInformationItem(
            title: "This Week",
            detail: formatPrice(weekTotal)
        ))

        // Last toll detected
        if let last = lastToll {
            let timeFormatter = DateFormatter()
            timeFormatter.timeStyle = .short
            let timeString = timeFormatter.string(from: last.timestamp ?? Date())

            items.append(CPInformationItem(
                title: "Last Toll",
                detail: "\(last.gantryName) • \(formatPrice(last.priceValue)) • \(timeString)"
            ))
        }

        // Savings stub (v2)
        items.append(CPInformationItem(
            title: "Savings",
            detail: "Coming soon"
        ))

        let template = CPInformationTemplate(
            title: "Toll Tracker",
            layout: .twoColumn,
            items: items,
            actions: []
        )

        return template
    }

    private func calculateTodayTotal() -> Decimal {
        let events = coreData.fetchEvents(for: Date())
        return events.reduce(Decimal.zero) { $0 + $1.priceValue }
    }

    private func calculateWeekTotal() -> Decimal {
        let calendar = Calendar.current
        guard let weekStart = calendar.date(from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: Date())) else { return 0 }
        let weekEnd = calendar.date(byAdding: .weekOfYear, value: 1, to: weekStart)!
        let events = coreData.fetchEvents(from: weekStart, to: weekEnd)
        return events.reduce(Decimal.zero) { $0 + $1.priceValue }
    }

    private func fetchLastToll() -> TollEventEntity? {
        let events = coreData.fetchEvents(for: Date())
        return events.first
    }

    private func formatPrice(_ price: Decimal) -> String {
        priceFormatter.string(from: price as NSDecimalNumber) ?? "$0.00"
    }
}

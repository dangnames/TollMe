import Foundation
import Combine
import CoreData

enum TimePeriod: String, CaseIterable, Identifiable {
    case today = "Today"
    case week = "Week"
    case month = "Month"
    case year = "Year"

    var id: String { rawValue }
}

struct DailySpend: Identifiable {
    let id = UUID()
    let date: Date
    let amount: Decimal

    var dayLabel: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE"
        return formatter.string(from: date)
    }
}

struct WeeklySpend: Identifiable {
    let id = UUID()
    let weekStart: Date
    let amount: Decimal

    var weekLabel: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        return formatter.string(from: weekStart)
    }
}

struct MonthlySpend: Identifiable {
    let id = UUID()
    let month: Date
    let amount: Decimal

    var monthLabel: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM"
        return formatter.string(from: month)
    }
}

final class DashboardViewModel: ObservableObject {
    private let coreData: CoreDataStack
    private var cancellables = Set<AnyCancellable>()

    @Published var selectedPeriod: TimePeriod = .today
    @Published var todayEvents: [TollEventEntity] = []
    @Published var todayTotal: Decimal = 0
    @Published var weekTotal: Decimal = 0
    @Published var monthTotal: Decimal = 0
    @Published var yearTotal: Decimal = 0
    @Published var dailySpends: [DailySpend] = []
    @Published var weeklySpends: [WeeklySpend] = []
    @Published var monthlySpends: [MonthlySpend] = []
    @Published var lastMonthTotal: Decimal = 0
    @Published var lastWeekTotal: Decimal = 0
    @Published var mostExpensiveGantry: (name: String, total: Decimal)?

    init(coreData: CoreDataStack = .shared) {
        self.coreData = coreData
    }

    func refresh() {
        refreshToday()
        refreshWeek()
        refreshMonth()
        refreshYear()
        refreshInsights()
    }

    func refreshToday() {
        todayEvents = coreData.fetchEvents(for: Date())
        todayTotal = todayEvents.reduce(Decimal.zero) { $0 + $1.priceValue }
    }

    func refreshWeek() {
        let calendar = Calendar.current
        let now = Date()
        guard let weekStart = calendar.date(from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: now)) else { return }
        let weekEnd = calendar.date(byAdding: .weekOfYear, value: 1, to: weekStart)!

        let events = coreData.fetchEvents(from: weekStart, to: weekEnd)
        weekTotal = events.reduce(Decimal.zero) { $0 + $1.priceValue }

        // Build daily spends for the week
        var spends: [DailySpend] = []
        for dayOffset in 0..<7 {
            guard let day = calendar.date(byAdding: .day, value: dayOffset, to: weekStart) else { continue }
            let dayEnd = calendar.date(byAdding: .day, value: 1, to: day)!
            let dayEvents = events.filter { event in
                guard let ts = event.timestamp else { return false }
                return ts >= day && ts < dayEnd
            }
            let amount = dayEvents.reduce(Decimal.zero) { $0 + $1.priceValue }
            spends.append(DailySpend(date: day, amount: amount))
        }
        dailySpends = spends

        // Last week comparison
        let lastWeekStart = calendar.date(byAdding: .weekOfYear, value: -1, to: weekStart)!
        let lastWeekEvents = coreData.fetchEvents(from: lastWeekStart, to: weekStart)
        lastWeekTotal = lastWeekEvents.reduce(Decimal.zero) { $0 + $1.priceValue }
    }

    func refreshMonth() {
        let calendar = Calendar.current
        let now = Date()
        guard let monthStart = calendar.date(from: calendar.dateComponents([.year, .month], from: now)) else { return }
        let monthEnd = calendar.date(byAdding: .month, value: 1, to: monthStart)!

        let events = coreData.fetchEvents(from: monthStart, to: monthEnd)
        monthTotal = events.reduce(Decimal.zero) { $0 + $1.priceValue }

        // Build weekly spends for the month
        var spends: [WeeklySpend] = []
        var weekCursor = monthStart
        while weekCursor < monthEnd {
            let nextWeek = min(calendar.date(byAdding: .weekOfYear, value: 1, to: weekCursor)!, monthEnd)
            let weekEvents = events.filter { event in
                guard let ts = event.timestamp else { return false }
                return ts >= weekCursor && ts < nextWeek
            }
            let amount = weekEvents.reduce(Decimal.zero) { $0 + $1.priceValue }
            spends.append(WeeklySpend(weekStart: weekCursor, amount: amount))
            weekCursor = nextWeek
        }
        weeklySpends = spends

        // Last month comparison
        let lastMonthStart = calendar.date(byAdding: .month, value: -1, to: monthStart)!
        let lastMonthEvents = coreData.fetchEvents(from: lastMonthStart, to: monthStart)
        lastMonthTotal = lastMonthEvents.reduce(Decimal.zero) { $0 + $1.priceValue }
    }

    func refreshYear() {
        let calendar = Calendar.current
        let now = Date()
        guard let yearStart = calendar.date(from: calendar.dateComponents([.year], from: now)) else { return }
        let yearEnd = calendar.date(byAdding: .year, value: 1, to: yearStart)!

        let events = coreData.fetchEvents(from: yearStart, to: yearEnd)
        yearTotal = events.reduce(Decimal.zero) { $0 + $1.priceValue }

        // Build monthly spends for the year
        var spends: [MonthlySpend] = []
        for monthOffset in 0..<12 {
            guard let month = calendar.date(byAdding: .month, value: monthOffset, to: yearStart) else { continue }
            let nextMonth = calendar.date(byAdding: .month, value: 1, to: month)!
            let monthEvents = events.filter { event in
                guard let ts = event.timestamp else { return false }
                return ts >= month && ts < nextMonth
            }
            let amount = monthEvents.reduce(Decimal.zero) { $0 + $1.priceValue }
            spends.append(MonthlySpend(month: month, amount: amount))
        }
        monthlySpends = spends
    }

    func refreshInsights() {
        let calendar = Calendar.current
        let now = Date()
        guard let monthStart = calendar.date(byAdding: .month, value: -1, to: now) else { return }

        let events = coreData.fetchEvents(from: monthStart, to: now)

        // Find most expensive gantry
        var gantryTotals: [String: Decimal] = [:]
        for event in events {
            let name = event.gantryName
            gantryTotals[name, default: 0] += event.priceValue
        }

        if let topGantry = gantryTotals.max(by: { $0.value < $1.value }) {
            mostExpensiveGantry = (name: topGantry.key, total: topGantry.value)
        }
    }

    func correctPrice(event: TollEventEntity, newPrice: Decimal) {
        guard let gantry = event.gantry else { return }
        _ = coreData.createCorrection(gantry: gantry, correctedPrice: newPrice)
        event.price = newPrice as NSDecimalNumber
        coreData.save()
        refresh()
    }

    // MARK: - Formatting

    static let priceFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .currency
        f.currencyCode = "USD"
        return f
    }()

    func formatPrice(_ price: Decimal) -> String {
        Self.priceFormatter.string(from: price as NSDecimalNumber) ?? "$0.00"
    }
}

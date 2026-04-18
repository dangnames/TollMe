import Foundation
import Combine

enum ExportFilter: String, CaseIterable, Identifiable {
    case all = "All"
    case business = "Business"
    case personal = "Personal"

    var id: String { rawValue }
}

enum ExportFormat: String, CaseIterable, Identifiable {
    case csv = "CSV"
    case pdf = "PDF"

    var id: String { rawValue }
}

final class ExportViewModel: ObservableObject {
    private let coreData: CoreDataStack

    @Published var startDate: Date = Calendar.current.date(byAdding: .month, value: -1, to: Date()) ?? Date()
    @Published var endDate: Date = Date()
    @Published var filter: ExportFilter = .all
    @Published var format: ExportFormat = .csv
    @Published var isExporting = false
    @Published var exportedURL: URL?
    @Published var exportError: String?

    init(coreData: CoreDataStack = .shared) {
        self.coreData = coreData
    }

    func export() {
        isExporting = true
        exportError = nil
        exportedURL = nil

        let events = fetchFilteredEvents()

        do {
            let url: URL
            switch format {
            case .csv:
                url = try CSVExporter.export(events: events, from: startDate, to: endDate)
            case .pdf:
                url = try PDFExporter.export(events: events, from: startDate, to: endDate, filter: filter)
            }
            exportedURL = url
        } catch {
            exportError = error.localizedDescription
        }

        isExporting = false
    }

    private func fetchFilteredEvents() -> [TollEventEntity] {
        let allEvents = coreData.fetchEvents(from: startDate, to: endDate)

        switch filter {
        case .all:
            return allEvents
        case .business:
            return allEvents.filter { $0.isBusiness }
        case .personal:
            return allEvents.filter { !$0.isBusiness }
        }
    }

    func eventCount() -> Int {
        fetchFilteredEvents().count
    }

    func totalAmount() -> Decimal {
        fetchFilteredEvents().reduce(Decimal.zero) { $0 + $1.priceValue }
    }

    func formatPrice(_ price: Decimal) -> String {
        DashboardViewModel.priceFormatter.string(from: price as NSDecimalNumber) ?? "$0.00"
    }
}

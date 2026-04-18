import Foundation

enum CSVExporter {
    static func export(events: [TollEventEntity], from startDate: Date, to endDate: Date) throws -> URL {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        let timeFormatter = DateFormatter()
        timeFormatter.dateFormat = "HH:mm:ss"

        var csv = "Date,Time,Toll Name,Latitude,Longitude,Amount,Trip ID,Business/Personal\n"

        for event in events {
            let date = dateFormatter.string(from: event.timestamp ?? Date())
            let time = timeFormatter.string(from: event.timestamp ?? Date())
            let name = (event.gantry?.name ?? "Unknown").replacingOccurrences(of: ",", with: ";")
            let lat = String(format: "%.6f", event.gantry?.latitude ?? 0)
            let lon = String(format: "%.6f", event.gantry?.longitude ?? 0)
            let amount = String(format: "%.2f", NSDecimalNumber(decimal: event.priceValue).doubleValue)
            let tripId = event.trip?.id?.uuidString ?? ""
            let type = event.isBusiness ? "Business" : "Personal"

            csv += "\(date),\(time),\"\(name)\",\(lat),\(lon),\(amount),\(tripId),\(type)\n"
        }

        let fileName = "TollTracker_\(dateFormatter.string(from: startDate))_to_\(dateFormatter.string(from: endDate)).csv"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        try csv.write(to: url, atomically: true, encoding: .utf8)
        return url
    }
}

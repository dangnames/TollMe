import UIKit
import Foundation

enum PDFExporter {
    static func export(
        events: [TollEventEntity],
        from startDate: Date,
        to endDate: Date,
        filter: ExportFilter
    ) throws -> URL {
        let pageWidth: CGFloat = 612
        let pageHeight: CGFloat = 792
        let margin: CGFloat = 50
        let contentWidth = pageWidth - margin * 2

        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "MMM d, yyyy"
        let timeFormatter = DateFormatter()
        timeFormatter.timeStyle = .short

        let priceFormatter = NumberFormatter()
        priceFormatter.numberStyle = .currency
        priceFormatter.currencyCode = "USD"

        let totalAmount = events.reduce(Decimal.zero) { $0 + $1.priceValue }
        let businessAmount = events.filter { $0.isBusiness }.reduce(Decimal.zero) { $0 + $1.priceValue }
        let personalAmount = events.filter { !$0.isBusiness }.reduce(Decimal.zero) { $0 + $1.priceValue }

        let pdfRenderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: pageWidth, height: pageHeight))

        let data = pdfRenderer.pdfData { context in
            var yOffset: CGFloat = margin

            func startNewPageIfNeeded(requiredSpace: CGFloat) {
                if yOffset + requiredSpace > pageHeight - margin {
                    drawFooter(context: context.cgContext, pageWidth: pageWidth, pageHeight: pageHeight, margin: margin)
                    context.beginPage()
                    yOffset = margin
                }
            }

            func drawText(_ text: String, at point: CGPoint, font: UIFont, color: UIColor = .white) {
                let attributes: [NSAttributedString.Key: Any] = [
                    .font: font,
                    .foregroundColor: color
                ]
                text.draw(at: point, withAttributes: attributes)
            }

            func drawLine(y: CGFloat) {
                context.cgContext.setStrokeColor(UIColor.gray.withAlphaComponent(0.3).cgColor)
                context.cgContext.setLineWidth(0.5)
                context.cgContext.move(to: CGPoint(x: margin, y: y))
                context.cgContext.addLine(to: CGPoint(x: pageWidth - margin, y: y))
                context.cgContext.strokePath()
            }

            // Page 1
            context.beginPage()

            // Title
            drawText("Toll Tracker Report", at: CGPoint(x: margin, y: yOffset),
                     font: .systemFont(ofSize: 24, weight: .bold), color: UIColor(red: 0, green: 0.78, blue: 0.33, alpha: 1))
            yOffset += 36

            // Date range
            let rangeText = "\(dateFormatter.string(from: startDate)) — \(dateFormatter.string(from: endDate))"
            drawText(rangeText, at: CGPoint(x: margin, y: yOffset),
                     font: .systemFont(ofSize: 14), color: .lightGray)
            yOffset += 24

            drawText("Filter: \(filter.rawValue)", at: CGPoint(x: margin, y: yOffset),
                     font: .systemFont(ofSize: 12), color: .lightGray)
            yOffset += 32

            drawLine(y: yOffset)
            yOffset += 16

            // Summary
            drawText("Summary", at: CGPoint(x: margin, y: yOffset),
                     font: .systemFont(ofSize: 18, weight: .semibold))
            yOffset += 28

            let formatP = { (d: Decimal) -> String in
                priceFormatter.string(from: d as NSDecimalNumber) ?? "$0.00"
            }

            drawText("Total Toll Expenses: \(formatP(totalAmount))", at: CGPoint(x: margin, y: yOffset),
                     font: .systemFont(ofSize: 14, weight: .medium))
            yOffset += 22

            drawText("Business: \(formatP(businessAmount))", at: CGPoint(x: margin + 16, y: yOffset),
                     font: .systemFont(ofSize: 13), color: .lightGray)
            yOffset += 20

            drawText("Personal: \(formatP(personalAmount))", at: CGPoint(x: margin + 16, y: yOffset),
                     font: .systemFont(ofSize: 13), color: .lightGray)
            yOffset += 20

            drawText("Total Events: \(events.count)", at: CGPoint(x: margin + 16, y: yOffset),
                     font: .systemFont(ofSize: 13), color: .lightGray)
            yOffset += 32

            drawLine(y: yOffset)
            yOffset += 16

            // Line items header
            drawText("Details", at: CGPoint(x: margin, y: yOffset),
                     font: .systemFont(ofSize: 18, weight: .semibold))
            yOffset += 28

            // Column headers
            let colDate: CGFloat = margin
            let colName: CGFloat = margin + 100
            let colAmount: CGFloat = margin + contentWidth - 100
            let colType: CGFloat = margin + contentWidth - 40

            drawText("Date/Time", at: CGPoint(x: colDate, y: yOffset),
                     font: .systemFont(ofSize: 10, weight: .bold), color: .lightGray)
            drawText("Toll Name", at: CGPoint(x: colName, y: yOffset),
                     font: .systemFont(ofSize: 10, weight: .bold), color: .lightGray)
            drawText("Amount", at: CGPoint(x: colAmount, y: yOffset),
                     font: .systemFont(ofSize: 10, weight: .bold), color: .lightGray)
            yOffset += 18

            drawLine(y: yOffset)
            yOffset += 8

            // Line items
            for event in events {
                startNewPageIfNeeded(requiredSpace: 40)

                let dateStr = dateFormatter.string(from: event.timestamp ?? Date())
                let timeStr = timeFormatter.string(from: event.timestamp ?? Date())
                let name = event.gantry?.name ?? "Unknown"
                let amount = formatP(event.priceValue)
                let type = event.isBusiness ? "B" : "P"

                drawText("\(dateStr)", at: CGPoint(x: colDate, y: yOffset),
                         font: .systemFont(ofSize: 10))
                drawText(timeStr, at: CGPoint(x: colDate, y: yOffset + 13),
                         font: .systemFont(ofSize: 9), color: .lightGray)
                drawText(name, at: CGPoint(x: colName, y: yOffset),
                         font: .systemFont(ofSize: 10))
                drawText(amount, at: CGPoint(x: colAmount, y: yOffset),
                         font: .systemFont(ofSize: 10, weight: .medium),
                         color: UIColor(red: 0, green: 0.78, blue: 0.33, alpha: 1))
                drawText(type, at: CGPoint(x: colType, y: yOffset),
                         font: .systemFont(ofSize: 9), color: .lightGray)

                yOffset += 30
            }

            drawFooter(context: context.cgContext, pageWidth: pageWidth, pageHeight: pageHeight, margin: margin)
        }

        let fileName = "TollTracker_\(dateFormatter.string(from: startDate))_to_\(dateFormatter.string(from: endDate)).pdf"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        try data.write(to: url)
        return url
    }

    private static func drawFooter(context: CGContext, pageWidth: CGFloat, pageHeight: CGFloat, margin: CGFloat) {
        let footerText = "Generated by Toll Tracker"
        let attributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 9),
            .foregroundColor: UIColor.lightGray
        ]
        let size = (footerText as NSString).size(withAttributes: attributes)
        footerText.draw(
            at: CGPoint(x: (pageWidth - size.width) / 2, y: pageHeight - margin + 10),
            withAttributes: attributes
        )
    }
}

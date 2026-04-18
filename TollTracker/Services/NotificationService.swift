import UserNotifications
import Foundation

final class NotificationService {
    static let shared = NotificationService()
    private init() {}

    func requestAuthorization() async -> Bool {
        do {
            return try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            print("Notification authorization error: \(error.localizedDescription)")
            return false
        }
    }

    func sendTollDetected(gantryName: String, price: Decimal, dailyTotal: Decimal) {
        let content = UNMutableNotificationContent()
        content.title = "Toll Detected"
        content.body = "Toll detected: \(formatPrice(price)) at \(gantryName). Today's total: \(formatPrice(dailyTotal))"
        content.sound = .default
        content.categoryIdentifier = "TOLL_DETECTED"
        content.userInfo = ["gantryName": gantryName]

        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: nil
        )

        UNUserNotificationCenter.current().add(request)
    }

    func registerCategories() {
        let correctAction = UNNotificationAction(
            identifier: "CORRECT_PRICE",
            title: "Correct Price",
            options: [.foreground]
        )

        let tollCategory = UNNotificationCategory(
            identifier: "TOLL_DETECTED",
            actions: [correctAction],
            intentIdentifiers: []
        )

        UNUserNotificationCenter.current().setNotificationCategories([tollCategory])
    }

    private func formatPrice(_ price: Decimal) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "USD"
        return formatter.string(from: price as NSDecimalNumber) ?? "$0.00"
    }
}

import Foundation
import UserNotifications

public struct ReminderTime: Equatable, Sendable {
    public let hour: Int
    public let minute: Int

    public init(_ date: Date) {
        hour = Calendar.current.component(.hour, from: date)
        minute = Calendar.current.component(.minute, from: date)
    }

    public var date: Date {
        Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: Date()) ?? Date()
    }
}

public enum Reminders {
    public static let identifier = "HeatLab.dailyStudy"
    public enum Failure: Error { case permissionDenied }

    public static func pending() async -> ReminderTime? {
        let requests = await UNUserNotificationCenter.current().pendingNotificationRequests()
        guard let trigger = requests.first(where: { $0.identifier == identifier })?.trigger as? UNCalendarNotificationTrigger,
              let date = trigger.nextTriggerDate() else { return nil }
        return ReminderTime(date)
    }

    static func request(_ time: ReminderTime) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = "HeatLab"
        content.body = "Ready for a few minutes of science practice?"
        let trigger = UNCalendarNotificationTrigger(
            dateMatching: DateComponents(hour: time.hour, minute: time.minute), repeats: true)
        return UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
    }

    #if SWIFT_PACKAGE
    package static func testRequest(_ time: ReminderTime) -> UNNotificationRequest { request(time) }
    #endif

    public static func schedule(_ time: ReminderTime) async throws {
        let center = UNUserNotificationCenter.current()
        guard try await center.requestAuthorization(options: [.alert]) else {
            throw Failure.permissionDenied
        }
        try await center.add(request(time))
    }

    public static func cancel() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        center.removeDeliveredNotifications(withIdentifiers: [identifier])
    }

    public static func denied() async -> Bool {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        return settings.authorizationStatus == .denied
    }
}

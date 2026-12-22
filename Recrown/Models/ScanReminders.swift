import Foundation
import UserNotifications

/// The one reminder Recrown sends: a notification on the day the next scan is due. It is
/// a local notification, set on this phone, and is set again whenever a scan is taken or
/// the rhythm changes.
nonisolated enum ScanReminders {
    static let identifier = "recrown.nextScan"
    /// The hour of the day the reminder arrives.
    static let hour = 10

    /// When to remind: at ten on the day the scan is due, or at ten on the next day that
    /// still has a ten o'clock ahead of it when that moment has passed.
    static func fireDate(
        lastScan: Date,
        cadence: ScanCadence,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> Date? {
        let due = cadence.nextScan(after: lastScan, calendar: calendar)
        let wanted = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: due)
        if let wanted, wanted > now { return wanted }
        let todayAtTen = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: now)
        if let todayAtTen, todayAtTen > now { return todayAtTen }
        return todayAtTen.flatMap { calendar.date(byAdding: .day, value: 1, to: $0) }
    }

    /// True when the person has let Recrown send notifications.
    static func isAllowed() async -> Bool {
        let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        return status == .authorized || status == .provisional || status == .ephemeral
    }

    /// Asks for permission the first time; afterwards it only reports what was decided.
    static func request() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    /// Sets the reminder for the scan after `lastScan`, replacing any earlier one, or takes
    /// it away when reminders are off, there is no scan yet or notifications aren't allowed.
    static func sync(enabled: Bool, cadence: ScanCadence, lastScan: Date?) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        guard enabled, let lastScan, await isAllowed(),
              let date = fireDate(lastScan: lastScan, cadence: cadence) else { return }

        let content = UNMutableNotificationContent()
        content.title = "Time for your next scan"
        content.body = "Five photos today keep your record comparable."
        content.sound = .default
        let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
        try? await center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
    }
}

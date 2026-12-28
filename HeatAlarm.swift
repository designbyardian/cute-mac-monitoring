import Foundation
import UserNotifications
import os

/// Decides when heat has lasted long enough to be worth a warning.
struct HeatAlarm {
    static let limit = 95.0
    /// Short dips do not restart the clock; only falling below this does.
    static let reset = 90.0
    static let duration: TimeInterval = 180
    static let pause: TimeInterval = 1800

    private var hotSince: Date?
    private var lastAlert: Date?

    mutating func shouldAlert(temperature: Double?, now: Date = Date()) -> Bool {
        guard let temperature else { return false }
        if temperature < HeatAlarm.reset { hotSince = nil }
        if temperature >= HeatAlarm.limit, hotSince == nil { hotSince = now }
        guard let hotSince, now.timeIntervalSince(hotSince) >= HeatAlarm.duration else { return false }
        if let lastAlert, now.timeIntervalSince(lastAlert) < HeatAlarm.pause { return false }
        lastAlert = now
        return true
    }
}

enum HeatNotifier {
    private static let log = Logger(subsystem: "local.monitor-mac", category: "notification")

    static func requestPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { granted, error in
            log.notice("permission granted: \(granted), error: \(error?.localizedDescription ?? "none", privacy: .public)")
        }
    }

    /// Calls `fallback` on the main thread when macOS does not let the app show notifications.
    static func send(temperature: Double, apps: [AppLoad], fallback: @escaping () -> Void) {
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            log.notice("sending alert, permission status: \(settings.authorizationStatus.rawValue)")
            guard settings.authorizationStatus == .authorized else { return DispatchQueue.main.async(execute: fallback) }
            let content = UNMutableNotificationContent()
            content.title = tr("MacBook kepanasan: CPU \(Int(temperature.rounded()))°", "MacBook is too hot: CPU \(Int(temperature.rounded()))°")
            content.body = tr("Sudah panas lebih dari 3 menit.", "It has been hot for more than 3 minutes.")
                + (apps.isEmpty ? "" : tr(" Paling membebani: ", " Using the most: ") + apps.map(\.text).joined(separator: ", ") + ".")
            content.sound = .default
            center.add(UNNotificationRequest(identifier: "heat", content: content, trigger: nil)) { error in
                guard let error else { return log.notice("alert handed to macOS") }
                log.error("not delivered: \(error.localizedDescription, privacy: .public)")
                DispatchQueue.main.async(execute: fallback)
            }
        }
    }
}

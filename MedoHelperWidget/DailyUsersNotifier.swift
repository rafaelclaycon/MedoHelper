//
//  DailyUsersNotifier.swift
//  MedoHelperWidget
//

import Foundation
import UserNotifications

/// Notifies once a day when today's users pass the number set in Hoje's Edit Widget.
/// It runs on each widget refresh, so the notification comes on the first refresh after
/// the number is passed, which can be up to an hour later when WidgetKit is saving its budget.
enum DailyUsersNotifier {

    private static let notifiedKey = "dailyUsersNotified"
    private static let ptBR = Locale(identifier: "pt_BR")

    static func notifyIfNeeded(summary: WidgetSummaryResponse, threshold: Int) async {
        let users = summary.activeUsers.today
        guard threshold > 0, users >= threshold else { return }

        // One mark per day and number, so raising the number in the middle of the day
        // still notifies again, and two Hoje widgets with different numbers each get theirs.
        let mark = "\(summary.day)#\(threshold)"
        let defaults = UserDefaults.standard
        var notified = (defaults.stringArray(forKey: notifiedKey) ?? []).filter { $0.hasPrefix("\(summary.day)#") }
        guard !notified.contains(mark) else { return }

        // The widget can't ask for permission; Helper does that at launch. Until it's
        // allowed, nothing is marked, so the first refresh after allowing still notifies.
        let center = UNUserNotificationCenter.current()
        let status = await center.notificationSettings().authorizationStatus
        guard status == .authorized || status == .provisional else { return }

        let content = UNMutableNotificationContent()
        content.title = "Passou de \(format(threshold)) usuários hoje"
        content.body = "\(format(users)) usuários até agora."
        content.sound = .default
        let request = UNNotificationRequest(identifier: "daily-users-\(mark)", content: content, trigger: nil)
        do {
            try await center.add(request)
        } catch {
            return
        }

        notified.append(mark)
        defaults.set(notified, forKey: notifiedKey)
    }

    private static func format(_ number: Int) -> String {
        number.formatted(.number.locale(ptBR))
    }
}

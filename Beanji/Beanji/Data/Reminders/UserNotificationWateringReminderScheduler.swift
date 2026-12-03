//
//  UserNotificationWateringReminderScheduler.swift
//  Beanji
//
//  Created by Eugenia Fanenstiel on 02.12.26.
//
//  Plans watering reminders as local notifications; needs no calendar access.

import Foundation
import UserNotifications

@MainActor
final class UserNotificationWateringReminderScheduler: WateringReminderScheduling {
    private let center: UNUserNotificationCenter
    private let calendar: Calendar

    init(
        center: UNUserNotificationCenter = .current(),
        calendar: Calendar = .current
    ) {
        self.center = center
        self.calendar = calendar
    }

    func requestAuthorization() async -> Bool {
        let settings = await center.notificationSettings()

        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .notDetermined:
            let granted = try? await center.requestAuthorization(
                options: [.alert, .sound]
            )
            return granted ?? false
        default:
            return false
        }
    }

    func schedule(_ request: WateringReminderRequest) {
        // The text holds only the plant name, never notes or other details.
        let content = UNMutableNotificationContent()
        content.title = LocalizedText.format("Water %@", request.plantName)
        content.sound = .default

        let components = calendar.dateComponents(
            [.year, .month, .day, .hour, .minute],
            from: request.fireDate
        )
        let trigger = UNCalendarNotificationTrigger(
            dateMatching: components,
            repeats: false
        )

        // The same identifier replaces an earlier reminder of this plant.
        center.add(
            UNNotificationRequest(
                identifier: request.plantID.uuidString,
                content: content,
                trigger: trigger
            )
        ) { _ in }
    }

    func cancel(plantID: UUID) {
        center.removePendingNotificationRequests(
            withIdentifiers: [plantID.uuidString]
        )
    }

    func reconcile(with requests: [WateringReminderRequest]) async {
        let wanted = Set(requests.map { $0.plantID.uuidString })
        let pending = await center.pendingNotificationRequests()
        let stale = pending.map(\.identifier).filter { !wanted.contains($0) }

        center.removePendingNotificationRequests(withIdentifiers: stale)
        for request in requests {
            schedule(request)
        }
    }
}

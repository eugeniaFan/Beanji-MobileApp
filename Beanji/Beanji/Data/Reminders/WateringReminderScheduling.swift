//
//  WateringReminderScheduling.swift
//  Beanji
//
//  Created by Eugenia Fanenstiel on 02.12.26.
//
//  Describes local watering reminders and decides which ones to plan.

import Foundation

// One reminder per plant. It carries only the plant name, never notes or other details.
struct WateringReminderRequest: Equatable {
    let plantID: UUID
    let plantName: String
    let fireDate: Date
}

// Plans and removes local reminders; the identifier of a reminder is the plant ID.
@MainActor
protocol WateringReminderScheduling {
    // Asks for permission on first use; false when notifications are not allowed.
    func requestAuthorization() async -> Bool

    // Replaces an existing reminder of the same plant.
    func schedule(_ request: WateringReminderRequest)
    func cancel(plantID: UUID)

    // Leaves exactly the given reminders planned and removes all others.
    func reconcile(with requests: [WateringReminderRequest]) async
}

enum WateringReminderPlanner {
    // iOS keeps at most 64 pending local notifications per app.
    static let maximumReminders = 64
    static let reminderHour = 9

    // Nil when the plant has reminders switched off.
    static func request(
        for plant: Plant,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> WateringReminderRequest? {
        guard plant.remindersEnabled else { return nil }

        let dueDate = plant.nextWateringDate(using: calendar)
        let dueMorning = calendar.date(
            bySettingHour: reminderHour,
            minute: 0,
            second: 0,
            of: dueDate
        )

        // Overdue plants get the next 9:00 that is still ahead.
        let fireDate: Date
        if let dueMorning, dueMorning > now {
            fireDate = dueMorning
        } else {
            fireDate = calendar.nextDate(
                after: now,
                matching: DateComponents(hour: reminderHour, minute: 0),
                matchingPolicy: .nextTime
            ) ?? now.addingTimeInterval(60)
        }

        return WateringReminderRequest(
            plantID: plant.id,
            plantName: plant.name,
            fireDate: fireDate
        )
    }

    // The reminders that fit into the iOS limit, soonest first.
    static func requests(
        for plants: [Plant],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [WateringReminderRequest] {
        let all = plants.compactMap {
            request(for: $0, now: now, calendar: calendar)
        }
        return Array(
            all.sorted { $0.fireDate < $1.fireDate }
                .prefix(maximumReminders)
        )
    }

    // Brings the scheduler in line with the stored plants, e.g. at app start.
    @MainActor
    static func reconcile(
        plants: [Plant],
        with scheduler: WateringReminderScheduling,
        now: Date = Date(),
        calendar: Calendar = .current
    ) async {
        await scheduler.reconcile(
            with: requests(for: plants, now: now, calendar: calendar)
        )
    }

    // Plans the plant's reminder, or removes it when reminders are off.
    @MainActor
    static func update(
        for plant: Plant,
        with scheduler: WateringReminderScheduling,
        now: Date = Date(),
        calendar: Calendar = .current
    ) {
        if let request = request(for: plant, now: now, calendar: calendar) {
            scheduler.schedule(request)
        } else {
            scheduler.cancel(plantID: plant.id)
        }
    }
}

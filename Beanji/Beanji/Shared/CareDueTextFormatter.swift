//
//  CareDueTextFormatter.swift
//  Beanji
//
//  Created by Eugenia Fanenstiel on 20.08.26.
//

import Foundation

// Prevents Care Tasks and Plant Detail from showing different due-status wording.
enum CareDueTextFormatter {
    // Shows when the plant was last watered, relative for today and yesterday.
    static func lastWateredText(
        lastWatered: Date,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> String {
        switch calendar.careDays(from: lastWatered, to: now) {
        case 0:
            return String(localized: "Last watered today")
        case 1:
            return String(localized: "Last watered yesterday")
        default:
            return LocalizedText.format(
                "Last watered %@",
                lastWatered.formatted(
                    .dateTime.day().month(.abbreviated)
                )
            )
        }
    }

    static func text(daysUntilDue days: Int, dueDate: Date) -> String {
        switch days {
        case ..<0:
            let overdueDays = abs(days)
            return overdueDays == 1
                ? String(localized: "Overdue since yesterday")
                : LocalizedText.format(
                    "%lld days overdue",
                    Int64(overdueDays)
                )

        case 0:
            return String(localized: "Due today")

        case 1:
            return String(localized: "Due tomorrow")

        default:
            return dueDate.formatted(
                .dateTime
                .weekday(.abbreviated)
                .day()
                .month(.abbreviated)
            )
        }
    }
}

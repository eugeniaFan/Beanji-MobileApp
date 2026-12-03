//
//  InMemoryWateringReminderScheduler.swift
//  Beanji
//
//  Created by Eugenia Fanenstiel on 02.12.26.
//
//  In-memory reminder scheduler for previews and tests.

import Foundation

@MainActor
final class InMemoryWateringReminderScheduler: WateringReminderScheduling {
    var isAuthorized: Bool
    private(set) var authorizationRequestCount = 0
    private(set) var scheduled: [UUID: WateringReminderRequest] = [:]

    init(isAuthorized: Bool = true) {
        self.isAuthorized = isAuthorized
    }

    func requestAuthorization() async -> Bool {
        authorizationRequestCount += 1
        return isAuthorized
    }

    func schedule(_ request: WateringReminderRequest) {
        scheduled[request.plantID] = request
    }

    func cancel(plantID: UUID) {
        scheduled[plantID] = nil
    }

    func reconcile(with requests: [WateringReminderRequest]) async {
        scheduled = Dictionary(
            uniqueKeysWithValues: requests.map { ($0.plantID, $0) }
        )
    }
}

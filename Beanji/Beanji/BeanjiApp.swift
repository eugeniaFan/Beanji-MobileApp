//
//  BeanjiApp.swift
//  Beanji
//
//  Created by Eugenia Fanenstiel on 14.08.26.
//

import SwiftUI
import SwiftData

// Production dependencies are assembled at the app boundary.
extension EnvironmentValues {
    @Entry var plantCatalog: PlantCatalogRepository = LocalPlantCatalog()

    // Nil outside the app (previews); BeanjiApp injects the notification scheduler.
    @Entry var reminderScheduler: WateringReminderScheduling? = nil

    @Entry var makeUserPlantRepository:
        @MainActor (ModelContext) -> UserPlantRepository = { modelContext in
            SwiftDataUserPlantRepository(modelContext: modelContext)
        }
    @Entry var makeCareEventRepository:
        @MainActor (ModelContext) -> CareEventRepository = { modelContext in
            SwiftDataCareEventRepository(modelContext: modelContext)
        }
}


@main
struct BeanjiApp: App {
    private let reminderScheduler: WateringReminderScheduling

    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            Plant.self,
            PlantSpeciesInfo.self,
            CareEvent.self,
        ])
        let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)

        do {
            return try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    // Created on the main actor, where the scheduler lives.
    init() {
        reminderScheduler = UserNotificationWateringReminderScheduler()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(\.reminderScheduler, reminderScheduler)
        }
        .modelContainer(sharedModelContainer)
    }
}

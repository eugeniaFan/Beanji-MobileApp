//
//  ContentView.swift
//  Beanji
//
//  Created by Eugenia Fanenstiel on 14.08.26.
//

import SwiftData
import SwiftUI

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.plantCatalog) private var plantCatalog
    @Environment(\.reminderScheduler) private var reminderScheduler
    @Environment(\.makeUserPlantRepository) private var makeUserPlantRepository
    @Environment(\.makeCareEventRepository) private var makeCareEventRepository
    @State private var allplantsViewModel: AllPlantsViewModel?

    var body: some View {
        TabView {
            CareTasksView(
                viewModel: CareTasksViewModel(
                    repository: makeUserPlantRepository(modelContext),
                    careEventRepository: makeCareEventRepository(modelContext),
                    reminderScheduler: reminderScheduler
                )
            )
            .tabItem {
                Label("Care Tasks", systemImage: "drop.fill")
            }
            Group {
                if let allplantsViewModel {
                    AllPlantsView(viewModel: allplantsViewModel)
                } else {
                    ProgressView()
                }
            }
            .tabItem {
                Label("Plants", systemImage: "leaf.fill")
            }
        }
        .task {
            guard allplantsViewModel == nil else { return }
            let repository = makeUserPlantRepository(modelContext)
            allplantsViewModel = AllPlantsViewModel(
                catalogService: plantCatalog,
                repository: repository,
                reminderScheduler: reminderScheduler
            )

            // Keeps the planned reminders in line with the stored plants.
            if let scheduler = reminderScheduler,
               let plants = try? repository.fetchAllPlants() {
                await WateringReminderPlanner.reconcile(
                    plants: plants,
                    with: scheduler
                )
            }
        }
    }
}

#Preview {
    ContentView()
        .environment(\.plantCatalog, PreviewPlantProvider())
        .environment(\.makeUserPlantRepository) { _ in
            InMemoryUserPlantRepository()
        }
        .environment(\.makeCareEventRepository) { _ in
            InMemoryCareEventRepository()
        }
        .modelContainer(
            for: [
                Plant.self,
                PlantSpeciesInfo.self,
                CareEvent.self
            ],
            inMemory: true
        )
}

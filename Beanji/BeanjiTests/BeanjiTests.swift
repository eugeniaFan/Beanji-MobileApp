//
//  BeanjiTests.swift
//  BeanjiTests
//
//  Created by Eugenia Fanenstiel on 14.08.26.

import Foundation
import ImageIO
import SwiftData
import Testing
import UIKit
@testable import Beanji


struct BeanjiTests {

    @Test
    @MainActor
    func bundledCatalogDecodesAndMapsBeanjiValues() async throws {
        let plants = try await LocalPlantCatalog()
            .searchPlants(matching: "")

        let monstera = plants.first { $0.speciesId == 1 }

        #expect(plants.count == 3)
        #expect(monstera?.commonName == "Swiss Cheese Plant")
        #expect(monstera?.watering == "Moderate")
        #expect(monstera?.wateringFrequency?.value == "7")
        #expect(
            monstera?.sunlight
                == ["Bright indirect light", "Medium indirect light"]
        )
        #expect(monstera?.careLevel == "Beginner friendly")
        #expect(monstera?.imageAssetName == nil)
    }

    @Test
    func localCatalogValidationRejectsDuplicateIDs() {
        let plant = makeBundledPlantEntry(id: 1)

        do {
            try BundledPlantEntry.validate([plant, plant])
            Issue.record("Expected duplicate catalog IDs to fail validation.")
        } catch let error as LocalCatalogValidationError {
            #expect(error == .duplicateID(1))
        } catch {
            Issue.record("Unexpected validation error: \(error)")
        }
    }

    @Test
    func localCatalogValidationRejectsEmptyRequiredNames() {
        let plant = makeBundledPlantEntry(commonName: "   ")

        do {
            try BundledPlantEntry.validate([plant])
            Issue.record("Expected an empty common name to fail validation.")
        } catch let error as LocalCatalogValidationError {
            #expect(
                error == .emptyRequiredValue(
                    plantID: 1,
                    field: "commonName"
                )
            )
        } catch {
            Issue.record("Unexpected validation error: \(error)")
        }
    }

    @Test
    func localCatalogValidationRejectsInvalidWateringIntervals() {
        let plant = makeBundledPlantEntry(wateringIntervalDays: 0)

        do {
            try BundledPlantEntry.validate([plant])
            Issue.record("Expected an invalid watering interval to fail validation.")
        } catch let error as LocalCatalogValidationError {
            #expect(
                error == .invalidWateringInterval(
                    plantID: 1,
                    value: 0
                )
            )
        } catch {
            Issue.record("Unexpected validation error: \(error)")
        }
    }

    @Test
    func localCatalogDecodingRejectsUnknownCareCategories() {
        let json = """
        [
          {
            "id": 1,
            "commonName": "Swiss Cheese Plant",
            "scientificName": "Monstera deliciosa",
            "wateringNeed": "sometimes",
            "wateringIntervalDays": 7,
            "lightRequirements": ["brightIndirect"],
            "careDifficulty": "beginnerFriendly",
            "isIndoor": true,
            "imageAssetName": null,
            "description": "Description"
          }
        ]
        """

        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(
                [BundledPlantEntry].self,
                from: Data(json.utf8)
            )
        }
    }

    @Test
    @MainActor
    func localImageAssetNameFlowsIntoPersistedSpeciesInfo() {
        let localPlant = makeBundledPlantEntry(
            imageAssetName: "monstera-deliciosa"
        )
        let species = localPlant.plantSpecies
        let speciesInfo = PlantSpeciesInfo(from: species)

        #expect(species.imageAssetName == "monstera-deliciosa")
        #expect(speciesInfo.imageAssetName == "monstera-deliciosa")
    }

    @Test
    @MainActor
    func clearingCatalogSearchShowsAllLocalPlantsAgain() async {
        let viewModel = AllPlantsViewModel(
            catalogService: TestPlantCatalog(),
            repository: InMemoryUserPlantRepository()
        )
        viewModel.selectedPage = .allPlants
        await viewModel.loadInitialData()

        let initialPlantCount = viewModel.filteredCatalogPlants.count
        #expect(initialPlantCount == 3)


        viewModel.searchText = "Monstera"

        let searchResultCount = viewModel.filteredCatalogPlants.count
        let firstSearchResultName = viewModel.filteredCatalogPlants.first?.commonName

        #expect(searchResultCount == 1)
        #expect(firstSearchResultName == "Swiss Cheese Plant")
        viewModel.searchText = ""

        let restoredPlantCount = viewModel.filteredCatalogPlants.count

        #expect(restoredPlantCount == 3)
    }

    @Test
    @MainActor
    func myPlantsSearchFiltersLoadedPlantsAndRestoresAll() async {
        let viewModel = AllPlantsViewModel(
            catalogService: TestPlantCatalog(),
            repository: InMemoryUserPlantRepository()
        )

        viewModel.selectedPage = .myPlants
        await viewModel.loadInitialData()

        let initialPlantCount = viewModel.filteredMyPlants.count

        viewModel.searchText = "Monstera"
        let matchingPlantNames = viewModel.filteredMyPlants.map { $0.name }
        #expect(matchingPlantNames == ["Monstera"])

        viewModel.searchText = ""
        let restoredPlantCount = viewModel.filteredMyPlants.count

        #expect(restoredPlantCount == initialPlantCount)
    }

    @Test
    @MainActor
    func manualAddRequiresPlantNameAndSpecies() {
        let repository = InMemoryUserPlantRepository()
        repository.mockPlants = []
        let viewModel = AddPlantViewModel(repository: repository)

        viewModel.name = "   "
        viewModel.speciesName = ""

        let didSave = viewModel.save()

        #expect(!didSave)
        #expect(
            viewModel.errorMessage
                == String(
                    localized: "Plant name and species are required."
                )
        )
        #expect(repository.mockPlants.isEmpty)
    }

    @Test
    @MainActor
    func manualAddPersistsTrimmedPlantValues() {
        let calendar = makeTestCalendar()
        let referenceDate = makeTestDate(
            year: 2026,
            month: 8,
            day: 20,
            using: calendar
        )
        let repository = InMemoryUserPlantRepository()
        repository.mockPlants = []
        let viewModel = AddPlantViewModel(
            repository: repository,
            now: { referenceDate }
        )

        viewModel.name = "  Bedroom Fern  "
        viewModel.speciesName = "  Nephrolepis exaltata  "
        viewModel.location = "  Bedroom  "
        viewModel.notes = "  Keep away from the radiator.  "
        viewModel.wateringIntervalDays = 4
        viewModel.fertilizingIntervalDays = 21

        let didSave = viewModel.save()
        let savedPlant = repository.mockPlants.first

        #expect(didSave)
        #expect(viewModel.errorMessage == nil)
        #expect(repository.mockPlants.count == 1)
        #expect(savedPlant?.name == "Bedroom Fern")
        #expect(savedPlant?.speciesName == "Nephrolepis exaltata")
        #expect(savedPlant?.location == "Bedroom")
        #expect(savedPlant?.notes == "Keep away from the radiator.")
        #expect(savedPlant?.lastWatered == referenceDate)
        #expect(savedPlant?.lastFertilized == referenceDate)
        #expect(savedPlant?.wateringIntervalDays == 4)
        #expect(savedPlant?.fertilizingIntervalDays == 21)
        #expect(savedPlant?.createdAt == referenceDate)
        #expect(savedPlant?.speciesInfo == nil)
    }

    @Test
    @MainActor
    func editPlantPersistsTrimmedValues() {
        let plant = makeTestPlant(
            name: "Bedroom Fern",
            lastWatered: Date(),
            wateringIntervalDays: 4
        )
        let repository = InMemoryUserPlantRepository()
        repository.mockPlants = [plant]
        let viewModel = EditPlantViewModel(
            plant: plant,
            repository: repository
        )

        viewModel.name = "  Office Fern  "
        viewModel.location = "   "
        viewModel.notes = "  Keep away from the radiator.  "

        let didSave = viewModel.save()

        #expect(didSave)
        #expect(plant.name == "Office Fern")
        #expect(plant.location == nil)
        #expect(plant.notes == "Keep away from the radiator.")
    }

    @Test
    @MainActor
    func manualPlantDetailHidesCatalogOnlyConditions() {
        let referenceDate = Date()
        let manualPlant = makeTestPlant(
            name: "Bedroom Fern",
            lastWatered: referenceDate,
            wateringIntervalDays: 4
        )
        let catalogPlant = makeTestPlant(
            name: "Monstera",
            lastWatered: referenceDate,
            wateringIntervalDays: 7
        )
        catalogPlant.speciesInfo = PlantSpeciesInfo(
            from: makePlantSpecies(
                id: 1,
                commonName: "Swiss Cheese Plant",
                scientificName: "Monstera deliciosa"
            )
        )
        let repository = InMemoryUserPlantRepository()

        let manualViewModel = PlantDetailViewModel(
            plant: manualPlant,
            repository: repository,
            plantSpeciesProvider: nil
        )
        let catalogViewModel = PlantDetailViewModel(
            plant: catalogPlant,
            repository: repository,
            plantSpeciesProvider: nil
        )

        #expect(!manualViewModel.hasSpeciesConditions)
        #expect(catalogViewModel.hasSpeciesConditions)
    }

    @Test
    @MainActor
    func fertilizingScheduleUsesLastFertilizedDate() {
        let calendar = makeTestCalendar()
        let lastFertilized = makeTestDate(
            year: 2026,
            month: 8,
            day: 1,
            using: calendar
        )
        let referenceDate = makeTestDate(
            year: 2026,
            month: 8,
            day: 20,
            using: calendar
        )
        let expectedDueDate = makeTestDate(
            year: 2026,
            month: 8,
            day: 22,
            using: calendar
        )
        let plant = makeTestPlant(
            name: "Bedroom Fern",
            lastWatered: referenceDate,
            wateringIntervalDays: 4
        )
        plant.lastFertilized = lastFertilized
        plant.fertilizingIntervalDays = 21

        #expect(plant.nextFertilizingDate(using: calendar) == expectedDueDate)
        #expect(
            plant.daysUntilNextFertilizing(
                using: calendar,
                referenceDate: referenceDate
            ) == 2
        )
    }

    @Test
    @MainActor
    func wateringTaskUsesPlantScheduleForDueStatus() {
        let calendar = makeTestCalendar()
        let lastWatered = makeTestDate(
            year: 2026,
            month: 8,
            day: 15,
            using: calendar
        )
        let expectedDueDate = makeTestDate(
            year: 2026,
            month: 8,
            day: 18,
            using: calendar
        )
        let dayBeforeDueDate = makeTestDate(
            year: 2026,
            month: 8,
            day: 17,
            using: calendar
        )
        let dayAfterDueDate = makeTestDate(
            year: 2026,
            month: 8,
            day: 19,
            using: calendar
        )
        let plant = makeTestPlant(
            name: "Monstera",
            lastWatered: lastWatered,
            wateringIntervalDays: 3
        )

        let task = CareTask.watering(
            for: plant,
            using: calendar
        )
        let daysBeforeDueDate = task.daysUntilDue(
            referenceDate: dayBeforeDueDate,
            using: calendar
        )
        let daysAfterDueDate = task.daysUntilDue(
            referenceDate: dayAfterDueDate,
            using: calendar
        )
        let isOverdueAfterDueDate = task.isOverdue(
            referenceDate: dayAfterDueDate,
            using: calendar
        )

        #expect(task.dueDate == expectedDueDate)
        #expect(daysBeforeDueDate == 1)
        #expect(daysAfterDueDate == -1)
        #expect(isOverdueAfterDueDate)
    }

    @Test
    @MainActor
    func selectedDayTasksFollowCalendarSelection() async {
        let calendar = makeTestCalendar()
        let referenceDate = makeTestDate(
            year: 2026,
            month: 8,
            day: 18,
            using: calendar
        )
        let repository = InMemoryUserPlantRepository()
        repository.mockPlants = [
            makeTestPlant(
                name: "Overdue",
                lastWatered: makeTestDate(
                    year: 2026,
                    month: 8,
                    day: 14,
                    using: calendar
                ),
                wateringIntervalDays: 3
            ),
            makeTestPlant(
                name: "Due Today",
                lastWatered: makeTestDate(
                    year: 2026,
                    month: 8,
                    day: 15,
                    using: calendar
                ),
                wateringIntervalDays: 3
            ),
            makeTestPlant(
                name: "Due Tomorrow",
                lastWatered: makeTestDate(
                    year: 2026,
                    month: 8,
                    day: 16,
                    using: calendar
                ),
                wateringIntervalDays: 3
            )
        ]

        let viewModel = CareTasksViewModel(
            repository: repository,
            careEventRepository: InMemoryCareEventRepository(),
            calendar: calendar,
            now: { referenceDate }
        )

        await viewModel.loadTasks()

        let todayTaskNames = viewModel.todayTasks.map { $0.plant.name }

        #expect(todayTaskNames == ["Overdue", "Due Today"])

        guard let overdueTask = viewModel.todayTasks.first(
            where: { $0.plant.name == "Overdue" }
        ) else {
            Issue.record("The expected overdue task is missing.")
            return
        }

        #expect(viewModel.isOverdue(overdueTask))
        #expect(
            viewModel.dueText(for: overdueTask)
                == String(localized: "Overdue since yesterday")
        )

        #expect(viewModel.isSelectedDateToday)
        #expect(
            viewModel.selectedDayTasks.map {$0.plant.name}
                == ["Overdue", "Due Today"]
        )

        viewModel.selectedDate = makeTestDate(
            year: 2026,
            month: 8,
            day: 19,
            using: calendar
        )

        #expect(!viewModel.isSelectedDateToday)
        #expect(
            viewModel.selectedDayTasks.map {$0.plant.name}
                == ["Due Tomorrow"]
        )

        let markedToday = viewModel.weekDays.filter { $0.isToday }

        #expect(markedToday.count == 1)
        #expect(markedToday.first?.date == calendar.startOfDay(for: referenceDate))

        viewModel.selectedDate = makeTestDate(
            year: 2026,
            month: 8,
            day: 20,
            using: calendar
        )

        #expect(viewModel.selectedDayTasks.isEmpty)

        viewModel.selectedDate = makeTestDate(
            year: 2026,
            month: 8,
            day: 17,
            using: calendar
        )

        #expect(viewModel.selectedDayTasks.isEmpty)

        viewModel.selectedDate = referenceDate

        #expect(viewModel.isSelectedDateToday)
        #expect(
            viewModel.selectedDayTasks.map {$0.plant.name}
                == ["Overdue", "Due Today"]
        )
    }

    @Test
    @MainActor
    func careEventLoadFailureKeepsOpenTasksVisible() async {
        let calendar = makeTestCalendar()
        let referenceDate = makeTestDate(
            year: 2026,
            month: 8,
            day: 18,
            using: calendar
        )
        let repository = InMemoryUserPlantRepository()
        let careEventRepository = ControlledCareEventRepository()

        repository.mockPlants = [
            makeTestPlant(
                name: "Due Today",
                lastWatered: makeTestDate(
                    year: 2026,
                    month: 8,
                    day: 15,
                    using: calendar
                ),
                wateringIntervalDays: 3
            )
        ]
        careEventRepository.shouldFailFetching = true

        let viewModel = CareTasksViewModel(
            repository: repository,
            careEventRepository: careEventRepository,
            calendar: calendar,
            now: { referenceDate }
        )

        await viewModel.loadTasks()

        #expect(viewModel.todayTasks.map { $0.plant.name } == ["Due Today"])
        #expect(
            viewModel.errorMessage
                == String(
                    localized: "Completed care tasks could not be loaded."
                )
        )
    }

    @Test
    @MainActor
    func weeklyCareScheduleStartsMondayAndMarksWateringDays() async {
        let calendar = makeTestCalendar()
        let referenceDate = makeTestDate(
            year: 2026,
            month: 8,
            day: 18,
            using: calendar
        )
        let monday = makeTestDate(
            year: 2026,
            month: 8,
            day: 17,
            using: calendar
        )
        let sunday = makeTestDate(
            year: 2026,
            month: 8,
            day: 23,
            using: calendar
        )

        let repository = InMemoryUserPlantRepository()
        repository.mockPlants = [
            makeTestPlant(
                name: "Due Thursday",
                lastWatered: makeTestDate(
                    year: 2026,
                    month: 8,
                    day: 17,
                    using: calendar
                ),
                wateringIntervalDays: 3
            ),
            makeTestPlant(
                name: "Due Sunday",
                lastWatered: makeTestDate(
                    year: 2026,
                    month: 8,
                    day: 20,
                    using: calendar
                ),
                wateringIntervalDays: 3
            ),
            makeTestPlant(
                name: "Due Next Week",
                lastWatered: makeTestDate(
                    year: 2026,
                    month: 8,
                    day: 21,
                    using: calendar
                ),
                wateringIntervalDays: 3
            )
        ]

        let viewModel = CareTasksViewModel(
            repository: repository,
            careEventRepository: InMemoryCareEventRepository(),
            calendar: calendar,
            now: { referenceDate }
        )

        await viewModel.loadTasks()

        let weekDays = viewModel.weekDays
        let markedDayNumbers = weekDays
            .filter(\.hasWateringTask)
            .map {
                calendar.component(
                    .day,
                    from: $0.date
                )
            }
        let todayDayNumbers = weekDays
            .filter(\.isToday)
            .map {
                calendar.component(
                    .day,
                    from: $0.date
                )
            }

        #expect(weekDays.count == 7)

        if let firstDate = weekDays.first?.date {
            #expect(
                calendar.isDate(
                    firstDate,
                    inSameDayAs: monday
                )
            )
        } else {
            Issue.record("The weekly schedule has no first day.")
        }

        if let lastDate = weekDays.last?.date {
            #expect(
                calendar.isDate(
                    lastDate,
                    inSameDayAs: sunday
                )
            )
        } else {
            Issue.record("The weekly schedule has no last day.")
        }

        #expect(markedDayNumbers == [20, 23])
        #expect(todayDayNumbers == [18])
    }

    @Test
    @MainActor
    func completingTaskKeepsItVisibleAndMovesCalendarMarker() async {
        let calendar = makeTestCalendar()
        let referenceDate = makeTestDate(
            year: 2026,
            month: 8,
            day: 18,
            using: calendar
        )
        let repository = InMemoryUserPlantRepository()
        let careEventRepository = InMemoryCareEventRepository()

        repository.mockPlants = [
            makeTestPlant(
                name: "Due Today",
                lastWatered: makeTestDate(
                    year: 2026,
                    month: 8,
                    day: 15,
                    using: calendar
                ),
                wateringIntervalDays: 3
            )
        ]

        let initialViewModel = CareTasksViewModel(
            repository: repository,
            careEventRepository: careEventRepository,
            calendar: calendar,
            now: { referenceDate }
        )
        await initialViewModel.loadTasks()
        guard let task = initialViewModel.todayTasks.first else {
            Issue.record("The expected task due today is missing.")
            return
        }

        await initialViewModel.complete(task)
        let reloadedViewModel = CareTasksViewModel(
            repository: repository,
            careEventRepository: careEventRepository,
            calendar: calendar,
            now: { referenceDate }
        )

        await reloadedViewModel.loadTasks()
        let todayTasks = reloadedViewModel.selectedDayTasks
        let completedTaskNames = todayTasks
            .filter(\.isCompleted)
            .map { $0.plant.name }
        let originalDueDay = reloadedViewModel.weekDays.first {
            calendar.isDate(
                $0.date,
                inSameDayAs: task.dueDate
            )
        }
        let nextDueDate = task.plant.nextWateringDate(using: calendar)
        let nextDueDay = reloadedViewModel.weekDays.first {
            calendar.isDate(
                $0.date,
                inSameDayAs: nextDueDate
            )
        }

        #expect(careEventRepository.mockEvents.count == 1)
        #expect(todayTasks.count == 1)
        #expect(completedTaskNames == ["Due Today"])
        #expect(originalDueDay?.hasWateringTask == false)
        #expect(nextDueDay?.hasWateringTask == true)

        reloadedViewModel.selectedDate = makeTestDate(
            year: 2026,
            month: 8,
            day: 19,
            using: calendar
        )
        #expect(reloadedViewModel.selectedDayTasks.isEmpty)

        reloadedViewModel.selectedDate = nextDueDate

        let upcomingTasks = reloadedViewModel.selectedDayTasks

        #expect(upcomingTasks.count == 1)
        #expect(upcomingTasks.first?.plant.id == task.plant.id)
        #expect(upcomingTasks.first?.isCompleted == false)
        #expect(upcomingTasks.first?.dueDate == nextDueDate)

        reloadedViewModel.selectedDate = referenceDate

        let completedToday = reloadedViewModel.selectedDayTasks

        #expect(completedToday.count == 1)
        #expect(completedToday.first?.plant.id == task.plant.id)
        #expect(completedToday.first?.isCompleted == true)
    }

    @Test
    @MainActor
    func completionKeepsCareEventReloadErrorVisible() async {
        let calendar = makeTestCalendar()
        let referenceDate = makeTestDate(
            year: 2026,
            month: 8,
            day: 18,
            using: calendar
        )
        let repository = InMemoryUserPlantRepository()
        let careEventRepository = ControlledCareEventRepository()

        repository.mockPlants = [
            makeTestPlant(
                name: "Due Today",
                lastWatered: makeTestDate(
                    year: 2026,
                    month: 8,
                    day: 15,
                    using: calendar
                ),
                wateringIntervalDays: 3
            )
        ]

        let viewModel = CareTasksViewModel(
            repository: repository,
            careEventRepository: careEventRepository,
            calendar: calendar,
            now: { referenceDate }
        )

        await viewModel.loadTasks()

        guard let task = viewModel.todayTasks.first else {
            Issue.record("The expected task due today is missing.")
            return
        }

        careEventRepository.shouldFailFetching = true
        await viewModel.complete(task)

        #expect(
            viewModel.errorMessage
                == String(
                    localized: "Completed care tasks could not be loaded."
                )
        )
    }

    @Test
    @MainActor
    func wateringCompletionPersistsCareEventAndUpdatesPlant() throws {
        let calendar = makeTestCalendar()
        let lastWatered = makeTestDate(
            year: 2026,
            month: 8,
            day: 15,
            using: calendar
        )
        let dueDate = makeTestDate(
            year: 2026,
            month: 8,
            day: 18,
            using: calendar
        )
        let completedAt = makeTestDate(
            year: 2026,
            month: 8,
            day: 19,
            using: calendar
        )

        let schema = Schema([
            Plant.self,
            PlantSpeciesInfo.self,
            CareEvent.self
        ])
        let configuration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: true
        )
        let container = try ModelContainer(
            for: schema,
            configurations: [configuration]
        )

        let plantRepository = SwiftDataUserPlantRepository(
            modelContext: container.mainContext
        )
        let careEventRepository = SwiftDataCareEventRepository(
            modelContext: container.mainContext
        )
        let plant = makeTestPlant(
            name: "Monstera",
            lastWatered: lastWatered,
            wateringIntervalDays: 3
        )

        try plantRepository.savePlant(plant)

        let event = try careEventRepository.recordWateringCompletion(
            for: plant,
            dueDate: dueDate,
            completedAt: completedAt
        )
        let storedEvents = try careEventRepository.fetchAllEvents()

        #expect(plant.lastWatered == completedAt)
        #expect(storedEvents.count == 1)
        #expect(storedEvents.first?.id == event.id)
        #expect(storedEvents.first?.plantID == plant.id)
        #expect(storedEvents.first?.plantName == "Monstera")
        #expect(storedEvents.first?.kind == CareKind.watering)
        #expect(storedEvents.first?.dueDate == dueDate)
        #expect(storedEvents.first?.completedAt == completedAt)
    }
}

private struct TestPlantCatalog: PlantCatalogRepository {
    private let plants = [
        makePlantSpecies(
            id: 1,
            commonName: "Swiss Cheese Plant",
            scientificName: "Monstera deliciosa"
        ),
        makePlantSpecies(
            id: 2,
            commonName: "Snake Plant",
            scientificName: "Dracaena trifasciata"
        ),
        makePlantSpecies(
            id: 3,
            commonName: "Golden Pothos",
            scientificName: "Epipremnum aureum"
        ),
    ]

    func searchPlants(matching query: String) async throws -> [PlantSpecies] {
        let trimmedQuery = query.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        guard !trimmedQuery.isEmpty else {
            return plants
        }

        return plants.filter { plant in
            plant.commonName.localizedCaseInsensitiveContains(trimmedQuery)
            || plant.scientificName.localizedCaseInsensitiveContains(trimmedQuery)
        }
    }

    func getPlantDetail(id: Int) async throws -> PlantSpecies {
        guard let plant = plants.first(
            where: { $0.speciesId == id }
        ) else {
            throw LocalPlantCatalogError.plantNotFound
        }
        return plant
    }
}

// Allows error-path tests to fail event loading without replacing repository behavior.
@MainActor
private final class ControlledCareEventRepository: CareEventRepository {
    private enum TestError: Error {
        case fetchFailed
    }

    private let storage = InMemoryCareEventRepository()
    var shouldFailFetching = false

    func fetchAllEvents() throws -> [CareEvent] {
        if shouldFailFetching {
            throw TestError.fetchFailed
        }

        return try storage.fetchAllEvents()
    }

    func recordWateringCompletion(
        for plant: Plant,
        dueDate: Date,
        completedAt: Date
    ) throws -> CareEvent {
        try storage.recordWateringCompletion(
            for: plant,
            dueDate: dueDate,
            completedAt: completedAt
        )
    }
}

private func makePlantSpecies(
    id: Int,
    commonName: String,
    scientificName: String
) -> PlantSpecies {
    PlantSpecies(
        speciesId: id,
        commonName: commonName,
        scientificName: scientificName,
        watering: nil,
        wateringFrequency: nil,
        sunlight: nil,
        maintenance: nil,
        indoor: true,
        careLevel: nil,
        description: nil
    )
}

private func makeBundledPlantEntry(
    id: Int = 1,
    commonName: String = "Swiss Cheese Plant",
    scientificName: String = "Monstera deliciosa",
    wateringIntervalDays: Int = 7,
    imageAssetName: String? = nil
) -> BundledPlantEntry {
    BundledPlantEntry(
        id: id,
        commonName: commonName,
        scientificName: scientificName,
        wateringNeed: .moderate,
        wateringIntervalDays: wateringIntervalDays,
        lightRequirements: [.brightIndirect, .mediumIndirect],
        careDifficulty: .beginnerFriendly,
        isIndoor: true,
        imageAssetName: imageAssetName,
        description: "An independently written description."
    )
}

private func makeTestCalendar() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    return calendar
}

private func makeTestDate(
    year: Int,
    month: Int,
    day: Int,
    using calendar: Calendar
) -> Date {
    calendar.date(
        from: DateComponents(
            year: year,
            month: month,
            day: day,
            hour: 12
        )
    )!
}

@MainActor
struct PlantCareScheduleTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    private func date(_ day: Int, hour: Int = 12) -> Date {
        calendar.date(
            from: DateComponents(year: 2026, month: 3, day: day, hour: hour)
        )!
    }

    @Test
    func nextWateringDateAddsInterval() {
        let plant = makeTestPlant(
            name: "A",
            lastWatered: date(1),
            wateringIntervalDays: 4
        )

        #expect(plant.nextWateringDate(using: calendar) == date(5))
    }

    @Test
    func daysUntilNextWateringIsNegativeWhenOverdue() {
        let plant = makeTestPlant(
            name: "A",
            lastWatered: date(1),
            wateringIntervalDays: 3
        )

        #expect(
            plant.daysUntilNextWatering(
                using: calendar,
                referenceDate: date(6)
            ) == -2
        )
        #expect(
            plant.daysUntilNextWatering(
                using: calendar,
                referenceDate: date(4)
            ) == 0
        )
    }

    @Test
    func daysUntilIgnoresTimeOfDay() {
        let plant = makeTestPlant(
            name: "A",
            lastWatered: date(1, hour: 23),
            wateringIntervalDays: 2
        )

        #expect(
            plant.daysUntilNextWatering(
                using: calendar,
                referenceDate: date(2, hour: 1)
            ) == 1
        )
    }

    @Test
    func fertilizingScheduleUsesItsOwnInterval() {
        let plant = makeTestPlant(
            name: "A",
            lastWatered: date(1),
            wateringIntervalDays: 3
        )

        #expect(plant.nextFertilizingDate(using: calendar) == date(31))
        #expect(
            plant.daysUntilNextFertilizing(
                using: calendar,
                referenceDate: date(1)
            ) == 30
        )
    }

    @Test
    func careTaskUsesTheSameDayCalculationAsPlant() {
        let plant = makeTestPlant(
            name: "A",
            lastWatered: date(1),
            wateringIntervalDays: 3
        )
        let task = CareTask.watering(for: plant, using: calendar)

        #expect(
            task.daysUntilDue(referenceDate: date(6), using: calendar)
                == plant.daysUntilNextWatering(
                    using: calendar,
                    referenceDate: date(6)
                )
        )
        #expect(task.isOverdue(referenceDate: date(6), using: calendar))
    }

    @Test
    func careDefaultsParseIntervals() {
        func species(
            watering: String? = nil,
            frequency: String? = nil
        ) -> PlantSpecies {
            PlantSpecies(
                speciesId: 1,
                commonName: "X",
                scientificName: "X x",
                watering: watering,
                wateringFrequency: frequency.map {
                    WateringFrequency(unit: "days", value: $0)
                },
                sunlight: nil,
                maintenance: nil,
                indoor: nil,
                imageAssetName: nil,
                careLevel: nil,
                description: nil
            )
        }

        #expect(CareDefaults.wateringIntervalDays(for: species(frequency: "5")) == 5)
        #expect(CareDefaults.wateringIntervalDays(for: species(frequency: "\"4-6\"")) == 4)
        #expect(CareDefaults.wateringIntervalDays(for: species(frequency: "abc")) == 7)
        #expect(CareDefaults.wateringIntervalDays(for: species(watering: "Frequent")) == 3)
        #expect(CareDefaults.wateringIntervalDays(for: species(watering: "minimum")) == 10)
        #expect(CareDefaults.wateringIntervalDays(for: species()) == 7)
        #expect(CareDefaults.fertilizingIntervalDays == 30)
    }
}

@MainActor
@Test
func lastWateredTextIsRelativeForTodayAndYesterday() {
    let calendar = makeTestCalendar()
    let now = makeTestDate(year: 2026, month: 8, day: 20, using: calendar)
    let yesterday = makeTestDate(year: 2026, month: 8, day: 19, using: calendar)
    let earlier = makeTestDate(year: 2026, month: 8, day: 10, using: calendar)

    #expect(
        CareDueTextFormatter.lastWateredText(
            lastWatered: now,
            now: now,
            calendar: calendar
        ) == String(localized: "Last watered today")
    )
    #expect(
        CareDueTextFormatter.lastWateredText(
            lastWatered: yesterday,
            now: now,
            calendar: calendar
        ) == String(localized: "Last watered yesterday")
    )
    #expect(
        CareDueTextFormatter.lastWateredText(
            lastWatered: earlier,
            now: now,
            calendar: calendar
        ) == LocalizedText.format(
            "Last watered %@",
            earlier.formatted(.dateTime.day().month(.abbreviated))
        )
    )
}

@MainActor
@Test
func detailViewModelShowsLastWateredOnlyForOwnPlants() {
    let calendar = makeTestCalendar()
    let now = Date()
    let plant = makeTestPlant(
        name: "Fern",
        lastWatered: now,
        wateringIntervalDays: 7
    )
    let viewModel = PlantDetailViewModel(
        plant: plant,
        repository: InMemoryUserPlantRepository(),
        plantSpeciesProvider: nil,
        calendar: calendar
    )

    #expect(viewModel.lastWateredText != nil)
}

@MainActor
@Test
func addPlantLimitsNameLocationAndNotes() {
    let viewModel = AddPlantViewModel(repository: InMemoryUserPlantRepository())

    viewModel.name = String(repeating: "n", count: 80)
    viewModel.location = String(repeating: "l", count: 80)
    viewModel.notes = String(repeating: "t", count: 700)

    #expect(viewModel.name.count == 50)
    #expect(viewModel.location.count == 50)
    #expect(viewModel.notes.count == 500)
}

@MainActor
@Test
func editPlantLimitsNameLocationAndNotes() {
    let plant = makeTestPlant(
        name: "Fern",
        lastWatered: Date(),
        wateringIntervalDays: 7
    )
    let viewModel = EditPlantViewModel(
        plant: plant,
        repository: InMemoryUserPlantRepository()
    )

    viewModel.name = String(repeating: "n", count: 80)
    viewModel.location = String(repeating: "l", count: 80)
    viewModel.notes = String(repeating: "t", count: 700)

    #expect(viewModel.name.count == 50)
    #expect(viewModel.location.count == 50)
    #expect(viewModel.notes.count == 500)
}

@MainActor
@Test
func addPlantSaveStoresLimitedValues() {
    let repository = InMemoryUserPlantRepository()
    repository.mockPlants = []
    let viewModel = AddPlantViewModel(repository: repository)

    viewModel.name = String(repeating: "n", count: 80)
    viewModel.speciesName = "Nephrolepis exaltata"
    viewModel.location = String(repeating: "l", count: 80)
    viewModel.notes = String(repeating: "t", count: 700)

    let didSave = viewModel.save()
    let savedPlant = repository.mockPlants.first

    #expect(didSave)
    #expect(savedPlant?.name.count == 50)
    #expect(savedPlant?.location?.count == 50)
    #expect(savedPlant?.notes?.count == 500)
}

@MainActor
@Test
func editPlantSaveCutsOverlongStoredValues() {
    let plant = makeTestPlant(
        name: String(repeating: "n", count: 80),
        lastWatered: Date(),
        wateringIntervalDays: 7
    )
    plant.location = String(repeating: "l", count: 80)
    plant.notes = String(repeating: "t", count: 700)
    let repository = InMemoryUserPlantRepository()
    repository.mockPlants = [plant]
    let viewModel = EditPlantViewModel(
        plant: plant,
        repository: repository
    )

    let didSave = viewModel.save()

    #expect(didSave)
    #expect(plant.name.count == 50)
    #expect(plant.location?.count == 50)
    #expect(plant.notes?.count == 500)
}

@MainActor
private func makeTestPlant(
    name: String,
    lastWatered: Date,
    wateringIntervalDays: Int
) -> Plant {
    Plant(
        name: name,
        speciesName: "Test species",
        lastWatered: lastWatered,
        lastFertilized: lastWatered,
        wateringIntervalDays: wateringIntervalDays,
        fertilizingIntervalDays: 30,
        createdAt: lastWatered
    )
}

// Builds a JPEG with EXIF and GPS metadata so tests can check that processing drops it.
private func makeJPEGWithGPS(width: Int, height: Int) -> Data {
    let format = UIGraphicsImageRendererFormat.default()
    format.scale = 1
    let image = UIGraphicsImageRenderer(
        size: CGSize(width: width, height: height),
        format: format
    ).image { context in
        UIColor.green.setFill()
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
    }

    let output = NSMutableData()
    let destination = CGImageDestinationCreateWithData(
        output,
        "public.jpeg" as CFString,
        1,
        nil
    )!
    let metadata: [CFString: Any] = [
        kCGImagePropertyGPSDictionary: [
            kCGImagePropertyGPSLatitude: 48.78,
            kCGImagePropertyGPSLatitudeRef: "N",
            kCGImagePropertyGPSLongitude: 9.18,
            kCGImagePropertyGPSLongitudeRef: "E",
        ],
        kCGImagePropertyExifDictionary: [
            kCGImagePropertyExifUserComment: "secret",
        ],
    ]
    CGImageDestinationAddImage(destination, image.cgImage!, metadata as CFDictionary)
    CGImageDestinationFinalize(destination)
    return output as Data
}

@Test
func photoProcessorShrinksLargeImageToMaxEdge() throws {
    let input = makeJPEGWithGPS(width: 3000, height: 1500)

    let output = try PlantPhotoProcessor.process(input)
    let result = try #require(UIImage(data: output))

    #expect(max(result.size.width, result.size.height) == 1024)
    #expect(result.size.width == 1024)
    #expect(result.size.height == 512)
    #expect(output.count <= PlantPhotoProcessor.maxByteCount)
}

@Test
func photoProcessorKeepsSmallImageSize() throws {
    let input = makeJPEGWithGPS(width: 400, height: 300)

    let output = try PlantPhotoProcessor.process(input)
    let result = try #require(UIImage(data: output))

    #expect(result.size.width == 400)
    #expect(result.size.height == 300)
}

@Test
func photoProcessorOutputIsJPEG() throws {
    let output = try PlantPhotoProcessor.process(
        makeJPEGWithGPS(width: 200, height: 200)
    )
    let source = try #require(CGImageSourceCreateWithData(output as CFData, nil))

    #expect(CGImageSourceGetType(source) as String? == "public.jpeg")
    #expect(output.starts(with: [0xFF, 0xD8]))
}

@Test
func photoProcessorRemovesGPSAndExifMetadata() throws {
    let input = makeJPEGWithGPS(width: 600, height: 400)
    let inputSource = try #require(CGImageSourceCreateWithData(input as CFData, nil))
    let inputProperties = try #require(
        CGImageSourceCopyPropertiesAtIndex(inputSource, 0, nil) as? [CFString: Any]
    )
    #expect(inputProperties[kCGImagePropertyGPSDictionary] != nil)

    let output = try PlantPhotoProcessor.process(input)
    let source = try #require(CGImageSourceCreateWithData(output as CFData, nil))
    let properties = try #require(
        CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
    )

    #expect(properties[kCGImagePropertyGPSDictionary] == nil)
    let exif = properties[kCGImagePropertyExifDictionary] as? [CFString: Any]
    #expect(exif?[kCGImagePropertyExifUserComment] == nil)
}

@Test
func photoProcessorRejectsInvalidData() {
    #expect(throws: PlantPhotoProcessor.PhotoError.invalidImage) {
        try PlantPhotoProcessor.process(Data([0x00, 0x01, 0x02]))
    }
}

@MainActor
@Test
func addPlantViewModelStoresProcessedPhoto() throws {
    let repository = InMemoryUserPlantRepository()
    repository.mockPlants = []
    let viewModel = AddPlantViewModel(repository: repository)
    viewModel.name = "Fern"
    viewModel.speciesName = "Nephrolepis exaltata"

    viewModel.setPhoto(from: makeJPEGWithGPS(width: 2000, height: 2000))
    let didSave = viewModel.save()

    let stored = try #require(repository.mockPlants.first?.photoData)
    let image = try #require(UIImage(data: stored))
    #expect(didSave)
    #expect(image.size.width == 1024)
}

@MainActor
@Test
func addPlantViewModelInvalidPhotoSetsErrorAndKeepsNoPhoto() {
    let viewModel = AddPlantViewModel(repository: InMemoryUserPlantRepository())

    viewModel.setPhoto(from: Data([0x00, 0x01]))

    #expect(viewModel.photoData == nil)
    #expect(viewModel.errorMessage != nil)
}

@MainActor
@Test
func editPlantViewModelRemovesPhotoOnSave() {
    let plant = makeTestPlant(
        name: "Fern",
        lastWatered: Date(),
        wateringIntervalDays: 7
    )
    plant.photoData = Data([0xFF, 0xD8])
    let repository = InMemoryUserPlantRepository()
    repository.mockPlants = [plant]
    let viewModel = EditPlantViewModel(plant: plant, repository: repository)

    viewModel.removePhoto()
    let didSave = viewModel.save()

    #expect(didSave)
    #expect(plant.photoData == nil)
}

@MainActor
@Test
func editPlantViewModelCancelKeepsStoredPhoto() {
    let plant = makeTestPlant(
        name: "Fern",
        lastWatered: Date(),
        wateringIntervalDays: 7
    )
    plant.photoData = Data([0xFF, 0xD8])
    let viewModel = EditPlantViewModel(
        plant: plant,
        repository: InMemoryUserPlantRepository()
    )

    viewModel.removePhoto()

    #expect(plant.photoData != nil)
}

// MARK: - Watering reminders

private func reminderCalendar() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    return calendar
}

private func reminderDate(
    _ day: Int,
    hour: Int,
    month: Int = 8,
    using calendar: Calendar
) -> Date {
    calendar.date(
        from: DateComponents(year: 2026, month: month, day: day, hour: hour)
    )!
}

@MainActor
@Test
func plantRemindersAreOffByDefault() {
    let plant = makeTestPlant(
        name: "Fern",
        lastWatered: Date(),
        wateringIntervalDays: 7
    )

    #expect(plant.remindersEnabled == false)
    #expect(WateringReminderPlanner.request(for: plant) == nil)
}

@MainActor
@Test
func reminderFiresAtNineOnDueDayWithOnlyThePlantName() throws {
    let calendar = reminderCalendar()
    let plant = makeTestPlant(
        name: "Fern",
        lastWatered: reminderDate(10, hour: 12, using: calendar),
        wateringIntervalDays: 3
    )
    plant.notes = "secret note"
    plant.remindersEnabled = true

    let request = try #require(
        WateringReminderPlanner.request(
            for: plant,
            now: reminderDate(11, hour: 12, using: calendar),
            calendar: calendar
        )
    )

    #expect(request.fireDate == reminderDate(13, hour: 9, using: calendar))
    #expect(request.plantID == plant.id)
    #expect(request.plantName == "Fern")
}

@MainActor
@Test
func overdueReminderFiresAtTheNextNineInTheFuture() throws {
    let calendar = reminderCalendar()
    let plant = makeTestPlant(
        name: "Fern",
        lastWatered: reminderDate(1, hour: 12, using: calendar),
        wateringIntervalDays: 3
    )
    plant.remindersEnabled = true

    let afterNine = try #require(
        WateringReminderPlanner.request(
            for: plant,
            now: reminderDate(10, hour: 10, using: calendar),
            calendar: calendar
        )
    )
    let beforeNine = try #require(
        WateringReminderPlanner.request(
            for: plant,
            now: reminderDate(10, hour: 7, using: calendar),
            calendar: calendar
        )
    )

    #expect(afterNine.fireDate == reminderDate(11, hour: 9, using: calendar))
    #expect(beforeNine.fireDate == reminderDate(10, hour: 9, using: calendar))
}

@MainActor
@Test
func switchingRemindersOnAsksForPermissionAndDenialShowsAHint() async {
    let scheduler = InMemoryWateringReminderScheduler(isAuthorized: false)
    let viewModel = AddPlantViewModel(
        repository: InMemoryUserPlantRepository(),
        reminderScheduler: scheduler
    )

    #expect(scheduler.authorizationRequestCount == 0)

    await viewModel.setRemindersEnabled(true)

    #expect(scheduler.authorizationRequestCount == 1)
    #expect(viewModel.remindersEnabled == false)
    #expect(viewModel.errorMessage != nil)

    scheduler.isAuthorized = true
    viewModel.errorMessage = nil
    await viewModel.setRemindersEnabled(true)
    await viewModel.setRemindersEnabled(false)

    #expect(scheduler.authorizationRequestCount == 2)
    #expect(viewModel.remindersEnabled == false)
    #expect(viewModel.errorMessage == nil)
}

@MainActor
@Test
func addPlantSchedulesReminderOnlyWhenEnabled() async throws {
    let scheduler = InMemoryWateringReminderScheduler()
    let repository = InMemoryUserPlantRepository()
    repository.mockPlants = []

    let withoutReminder = AddPlantViewModel(
        repository: repository,
        reminderScheduler: scheduler
    )
    withoutReminder.name = "Fern"
    withoutReminder.speciesName = "Nephrolepis"
    #expect(withoutReminder.save())
    #expect(scheduler.scheduled.isEmpty)

    let withReminder = AddPlantViewModel(
        repository: repository,
        reminderScheduler: scheduler
    )
    withReminder.name = "Ficus"
    withReminder.speciesName = "Ficus elastica"
    await withReminder.setRemindersEnabled(true)
    #expect(withReminder.save())

    let saved = try #require(repository.mockPlants.first { $0.name == "Ficus" })
    #expect(saved.remindersEnabled)
    #expect(scheduler.scheduled.count == 1)
    #expect(scheduler.scheduled[saved.id]?.plantName == "Ficus")
}

@MainActor
@Test
func editPlantReschedulesAndRemovesReminder() async throws {
    let calendar = Calendar.current
    let plant = makeTestPlant(
        name: "Fern",
        lastWatered: calendar.date(
            from: DateComponents(year: 2100, month: 1, day: 1, hour: 12)
        )!,
        wateringIntervalDays: 7
    )
    plant.remindersEnabled = true
    let repository = InMemoryUserPlantRepository()
    repository.mockPlants = [plant]
    let scheduler = InMemoryWateringReminderScheduler()
    let viewModel = EditPlantViewModel(
        plant: plant,
        repository: repository,
        reminderScheduler: scheduler
    )

    viewModel.wateringIntervalDays = 3
    #expect(viewModel.save())

    let expected = calendar.date(
        from: DateComponents(year: 2100, month: 1, day: 4, hour: 9)
    )!
    #expect(scheduler.scheduled[plant.id]?.fireDate == expected)

    await viewModel.setRemindersEnabled(false)
    #expect(viewModel.save())
    #expect(plant.remindersEnabled == false)
    #expect(scheduler.scheduled[plant.id] == nil)
}

@MainActor
@Test
func completingWateringMovesTheReminderToTheNewDueDate() async throws {
    let calendar = reminderCalendar()
    let now = reminderDate(18, hour: 12, using: calendar)
    let plant = makeTestPlant(
        name: "Fern",
        lastWatered: reminderDate(10, hour: 12, using: calendar),
        wateringIntervalDays: 3
    )
    plant.remindersEnabled = true
    let repository = InMemoryUserPlantRepository()
    repository.mockPlants = [plant]
    let scheduler = InMemoryWateringReminderScheduler()
    let viewModel = CareTasksViewModel(
        repository: repository,
        careEventRepository: InMemoryCareEventRepository(),
        reminderScheduler: scheduler,
        calendar: calendar,
        now: { now }
    )

    await viewModel.loadTasks()
    let task = try #require(viewModel.openTasks.first)
    await viewModel.complete(task)

    #expect(
        scheduler.scheduled[plant.id]?.fireDate
            == reminderDate(21, hour: 9, using: calendar)
    )
}

@MainActor
@Test
func deletingAPlantRemovesItsReminder() async throws {
    let plant = makeTestPlant(
        name: "Fern",
        lastWatered: Date(),
        wateringIntervalDays: 7
    )
    plant.remindersEnabled = true
    let repository = InMemoryUserPlantRepository()
    repository.mockPlants = [plant]
    let scheduler = InMemoryWateringReminderScheduler()
    scheduler.schedule(try #require(WateringReminderPlanner.request(for: plant)))
    let viewModel = AllPlantsViewModel(
        catalogService: TestPlantCatalog(),
        repository: repository,
        reminderScheduler: scheduler
    )

    await viewModel.deletePlant(plant)

    #expect(scheduler.scheduled.isEmpty)
}

@MainActor
@Test
func reconcileKeepsOnlyTheSixtyFourNextRemindersAndDropsStaleOnes() async {
    let calendar = reminderCalendar()
    let now = reminderDate(1, hour: 8, month: 1, using: calendar)
    let plants = (0 ..< 70).map { index -> Plant in
        let plant = makeTestPlant(
            name: "Plant \(index)",
            lastWatered: now,
            wateringIntervalDays: index + 1
        )
        plant.remindersEnabled = true
        return plant
    }
    let switchedOff = makeTestPlant(
        name: "Off",
        lastWatered: now,
        wateringIntervalDays: 1
    )
    let scheduler = InMemoryWateringReminderScheduler()
    let staleID = UUID()
    scheduler.schedule(
        WateringReminderRequest(plantID: staleID, plantName: "Old", fireDate: now)
    )

    await WateringReminderPlanner.reconcile(
        plants: plants + [switchedOff],
        with: scheduler,
        now: now,
        calendar: calendar
    )

    #expect(scheduler.scheduled.count == 64)
    #expect(scheduler.scheduled[staleID] == nil)
    #expect(scheduler.scheduled[switchedOff.id] == nil)
    #expect(scheduler.scheduled[plants[63].id] != nil)
    #expect(scheduler.scheduled[plants[64].id] == nil)
}

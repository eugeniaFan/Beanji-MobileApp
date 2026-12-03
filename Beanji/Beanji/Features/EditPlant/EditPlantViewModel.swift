//
//  EditPlantViewModel.swift
//  Beanji
//
//  Created by Eugenia Fanenstiel on 11.08.26.
//

import Foundation
import Observation

@Observable
@MainActor
final class EditPlantViewModel {
    var plant: Plant
    private let repository: UserPlantRepository
    private let reminderScheduler: WateringReminderScheduling

    // Plain storage behind the limited text fields; no property observers under @Observable.
    private var nameInput: String
    private var locationInput: String
    private var notesInput: String

    var name: String {
        get { nameInput }
        set {
            nameInput = PlantInputLimits.limited(
                newValue,
                to: PlantInputLimits.nameLength
            )
        }
    }
    var location: String {
        get { locationInput }
        set {
            locationInput = PlantInputLimits.limited(
                newValue,
                to: PlantInputLimits.locationLength
            )
        }
    }
    var notes: String {
        get { notesInput }
        set {
            notesInput = PlantInputLimits.limited(
                newValue,
                to: PlantInputLimits.notesLength
            )
        }
    }
    var photoData: Data?
    private(set) var remindersEnabled: Bool
    var wateringIntervalDays: Int
    var fertilizingIntervalDays: Int
    var errorMessage: String?

    var onPlantUpdated: (() -> Void)?

    init(
        plant: Plant,
        repository: UserPlantRepository,
        reminderScheduler: WateringReminderScheduling? = nil
    ) {
        self.plant = plant
        self.repository = repository
        // Without a scheduler (previews, tests) reminders stay in memory.
        self.reminderScheduler = reminderScheduler
            ?? InMemoryWateringReminderScheduler()

        // Older values longer than the limits stay visible and are cut on save.
        self.nameInput = plant.name
        self.locationInput = plant.location ?? ""
        self.notesInput = plant.notes ?? ""
        self.photoData = plant.photoData
        self.remindersEnabled = plant.remindersEnabled
        self.wateringIntervalDays = plant.wateringIntervalDays
        self.fertilizingIntervalDays = plant.fertilizingIntervalDays
    }

    var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    // Shrinks the picked photo; on failure the previous photo stays and an error is shown.
    func setPhoto(from data: Data) {
        do {
            photoData = try PlantPhotoProcessor.process(data)
            errorMessage = nil
        } catch PlantPhotoProcessor.PhotoError.tooLarge {
            errorMessage = String(localized: "The photo is still larger than 1 MB after resizing.")
        } catch {
            errorMessage = String(localized: "The photo could not be used.")
        }
    }

    // Asks for notification permission only when reminders are switched on.
    func setRemindersEnabled(_ isEnabled: Bool) async {
        guard isEnabled else {
            remindersEnabled = false
            return
        }

        if await reminderScheduler.requestAuthorization() {
            remindersEnabled = true
        } else {
            remindersEnabled = false
            errorMessage = String(
                localized: "Notifications are turned off for Beanji. Allow them in Settings to get watering reminders."
            )
        }
    }

    func removePhoto() {
        photoData = nil
    }

    func save() -> Bool {
        guard canSave else { return false }

        let trimmedName = PlantInputLimits.cleaned(
            name,
            limit: PlantInputLimits.nameLength
        )
        let trimmedLocation = PlantInputLimits.cleaned(
            location,
            limit: PlantInputLimits.locationLength
        )
        let trimmedNotes = PlantInputLimits.cleaned(
            notes,
            limit: PlantInputLimits.notesLength
        )

        plant.name = trimmedName
        plant.location = trimmedLocation.isEmpty ? nil : trimmedLocation
        plant.notes = trimmedNotes.isEmpty ? nil : trimmedNotes
        plant.photoData = photoData
        plant.remindersEnabled = remindersEnabled
        plant.wateringIntervalDays = wateringIntervalDays
        plant.fertilizingIntervalDays = fertilizingIntervalDays

        do {
            try repository.updatePlant(plant)
            WateringReminderPlanner.update(for: plant, with: reminderScheduler)
            errorMessage = nil
            onPlantUpdated?()
            return true
        } catch {
            errorMessage = String(localized: "The plant could not be saved.")
            return false
        }
    }
}

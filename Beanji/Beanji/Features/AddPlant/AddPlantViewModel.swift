//
//  AddPlantViewModel.swift
//  Beanji
//
//  Created by Eugenia Fanenstiel on 20.08.26.
//

import Foundation
import Observation

// Caps free-text input so a single plant cannot store unbounded text.
enum PlantInputLimits {
    static let nameLength = 50
    static let locationLength = 50
    static let notesLength = 500

    // Cuts text to the limit; used while typing and again when saving.
    static func limited(_ text: String, to limit: Int) -> String {
        text.count > limit ? String(text.prefix(limit)) : text
    }

    // Trims whitespace and cuts to the limit for the stored value.
    static func cleaned(_ text: String, limit: Int) -> String {
        limited(
            text.trimmingCharacters(in: .whitespacesAndNewlines),
            to: limit
        )
        .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

@Observable
@MainActor
final class AddPlantViewModel {
    private let repository: UserPlantRepository
    private let reminderScheduler: WateringReminderScheduling
    private let now: () -> Date

    // Plain storage behind the limited text fields; no property observers under @Observable.
    private var nameInput = ""
    private var locationInput = ""
    private var notesInput = ""

    var name: String {
        get { nameInput }
        set {
            nameInput = PlantInputLimits.limited(
                newValue,
                to: PlantInputLimits.nameLength
            )
        }
    }
    var speciesName = ""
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
    private(set) var remindersEnabled = false
    var lastWatered: Date
    var lastFertilized: Date
    var wateringIntervalDays = 7
    var fertilizingIntervalDays = 30
    var errorMessage: String?
    var onPlantSaved: (() -> Void)?

    init(
        repository: UserPlantRepository,
        reminderScheduler: WateringReminderScheduling? = nil,
        now: @escaping () -> Date = { Date() }
    ) {
        self.repository = repository
        // Without a scheduler (previews, tests) reminders stay in memory.
        self.reminderScheduler = reminderScheduler
            ?? InMemoryWateringReminderScheduler()
        self.now = now

        let initialDate = now()
        lastWatered = initialDate
        lastFertilized = initialDate
    }

    var canSave: Bool {
        !trimmedName.isEmpty && !trimmedSpeciesName.isEmpty
    }

    func save() -> Bool {
        guard canSave else {
            errorMessage = String(
                localized: "Plant name and species are required."
            )
            return false
        }

        let plant = Plant(
            name: trimmedName,
            speciesName: trimmedSpeciesName,
            lastWatered: lastWatered,
            lastFertilized: lastFertilized,
            wateringIntervalDays: wateringIntervalDays,
            fertilizingIntervalDays: fertilizingIntervalDays,
            createdAt: now(),
            notes: optionalText(
                notes,
                limit: PlantInputLimits.notesLength
            ),
            photoData: photoData,
            location: optionalText(
                location,
                limit: PlantInputLimits.locationLength
            ),
            remindersEnabled: remindersEnabled
        )

        do {
            try repository.savePlant(plant)
            WateringReminderPlanner.update(
                for: plant,
                with: reminderScheduler,
                now: now()
            )
            errorMessage = nil
            onPlantSaved?()
            return true
        } catch {
            errorMessage = String(localized: "The plant could not be saved.")
            return false
        }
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

    private var trimmedName: String {
        PlantInputLimits.cleaned(name, limit: PlantInputLimits.nameLength)
    }

    private var trimmedSpeciesName: String {
        speciesName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // Stores empty optional fields as nil so manual plants match repository-created plants.
    private func optionalText(_ value: String, limit: Int) -> String? {
        let trimmedValue = PlantInputLimits.cleaned(value, limit: limit)

        return trimmedValue.isEmpty ? nil : trimmedValue
    }
}

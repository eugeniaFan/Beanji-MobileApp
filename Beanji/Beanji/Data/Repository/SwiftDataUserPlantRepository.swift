//
//  SwiftDataUserPlantRepository.swift
//  Beanji
//
//  Created by Eugenia Fanenstiel on 25.06.26.
//
//  Persists the user's plants with SwiftData.

import Foundation
import SwiftData

@MainActor
final class SwiftDataUserPlantRepository: UserPlantRepository {
    private let modelContext: ModelContext

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
    }

    // MARK: - Public Fetch Methods

    func fetchAllPlants() throws -> [Plant] {
        let descriptor = FetchDescriptor<Plant>(sortBy: [
            SortDescriptor(\.createdAt, order: .reverse)
        ])
        
        do {
            return try modelContext.fetch(descriptor)
        } catch {
            throw UserPlantRepositoryError.fetchFailed(underlying: error)
        }
    }

    // MARK: - CRUD Operations

    func savePlant(_ plant: Plant) throws {
        modelContext.insert(plant)

        do {
            try modelContext.save()
        } catch {
            throw UserPlantRepositoryError.saveFailed(
                underlying: error
            )
        }
    }

    func deletePlant(_ plant: Plant) throws {
        modelContext.delete(plant)

        do {
            try modelContext.save()
        } catch {
            throw UserPlantRepositoryError.deleteFailed(
                underlying: error
            )
        }
    }

    func updatePlant(_ plant: Plant) throws {
        do {
            try modelContext.save()
        } catch {
            throw UserPlantRepositoryError.updateFailed(
                underlying: error
            )
        }
    }

    func addSpeciesToMyPlants(
        from species: PlantSpecies,
        userPlantName: String?
    ) async throws -> Plant {
        do {
            let speciesInfo = try upsertSpeciesInfo(from: species)
            let plant = Plant(
                name: userPlantName?.isEmpty == false
                    ? userPlantName!
                    : species.commonName,
                speciesName: species.scientificName,
                lastWatered: Date(),
                lastFertilized: Date(),
                wateringIntervalDays: CareDefaults.wateringIntervalDays(for: species),
                fertilizingIntervalDays: CareDefaults.fertilizingIntervalDays,
                createdAt: Date(),
                notes: nil,
                photoData: nil,
                location: nil,
                speciesInfo: speciesInfo
            )

            modelContext.insert(plant)
            try modelContext.save()

            return plant

        } catch {
            throw UserPlantRepositoryError.saveFailed(underlying: error)
        }
    }

    private func upsertSpeciesInfo(from species: PlantSpecies) throws -> PlantSpeciesInfo {
        let speciesId = species.speciesId

        let descriptor = FetchDescriptor<PlantSpeciesInfo>(
            predicate: #Predicate<PlantSpeciesInfo> { info in
                info.speciesInfoId == speciesId
            }
        )

        if let existingInfo = try modelContext.fetch(descriptor).first {
            existingInfo.update(from: species)
            return existingInfo
        }

        let newInfo = PlantSpeciesInfo(from: species)
        modelContext.insert(newInfo)
        return newInfo
    }

    // MARK: - Species Refresh
    func refreshPlantSpeciesInfo(
        for plant: Plant,
        using provider: PlantSpeciesProvider
    ) async throws {
        guard let speciesInfo = plant.speciesInfo else { return }

        let latestSpecies = try await provider.getPlantDetail(
            id: speciesInfo.speciesInfoId
        )

        speciesInfo.update(from: latestSpecies)

        do {
            try modelContext.save()
        } catch {
            throw UserPlantRepositoryError.updateFailed(
                underlying: error
            )
        }
    }
}

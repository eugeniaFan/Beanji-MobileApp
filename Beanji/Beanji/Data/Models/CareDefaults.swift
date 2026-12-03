//
//  CareDefaults.swift
//  Beanji
//
//  Domain rules for default care intervals, independent of persistence.

import Foundation

enum CareDefaults {
    static let fertilizingIntervalDays = 30
    static let fallbackWateringIntervalDays = 7

    // Derives a watering interval in days from catalog metadata.
    static func wateringIntervalDays(for species: PlantSpecies) -> Int {
        guard let value = species.wateringFrequency?.value else {
            switch species.watering?.lowercased() {
            case "frequent":
                return 3
            case "minimum":
                return 10
            default:
                return fallbackWateringIntervalDays
            }
        }

        let cleaned =
            value
            .replacingOccurrences(of: "\"", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        if cleaned.contains("-") {
            let firstValue = cleaned.split(separator: "-").first
            return Int(firstValue ?? "") ?? fallbackWateringIntervalDays
        }

        return Int(cleaned) ?? fallbackWateringIntervalDays
    }
}

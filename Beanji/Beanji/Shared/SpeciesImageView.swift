//
//  SpeciesImageView.swift
//  Beanji
//
//  Created by Eugenia Fanenstiel on 28.06.26.
//

import SwiftUI

struct SpeciesImageView: View {
    let species: PlantSpecies
    var height: CGFloat = 140
    var width: CGFloat = 160
    var cornerRadius: CGFloat = 18
    var placeholderIcon: String = "leaf.fill"

    var body: some View {
        ZStack {
            if let imageAssetName = species.imageAssetName {
                Image(imageAssetName)
                    .resizable()
                    .scaledToFill()
            } else {
                Color.green.opacity(0.1)
                Image(systemName: placeholderIcon)
                    .font(.system(size: 48))
                    .foregroundStyle(.green.opacity(0.4))
            }
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
    }
}

#Preview {
    let species = PlantSpecies(
        speciesId: 1,
        commonName: "Monstera",
        scientificName: "Monstera deliciosa",
        watering: nil,
        wateringFrequency: nil,
        sunlight: nil,
        maintenance: nil,
        indoor: nil,
        careLevel: nil,
        description: nil,
    )
    
    SpeciesImageView(species: species)
        .padding()
}

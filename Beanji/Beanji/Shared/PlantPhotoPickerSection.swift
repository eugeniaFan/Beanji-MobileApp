//
//  PlantPhotoPickerSection.swift
//  Beanji
//
//  Photo picker rows shared by the add and edit forms.
//

import PhotosUI
import SwiftUI

// PhotosPicker runs out of process, so no photo library permission is needed.
struct PlantPhotoPickerSection: View {
    let photoData: Data?
    let onPick: (Data) -> Void
    let onRemove: () -> Void

    @State private var selection: PhotosPickerItem?

    var body: some View {
        if let photoData, let uiImage = UIImage(data: photoData) {
            Image(uiImage: uiImage)
                .resizable()
                .scaledToFill()
                .frame(maxWidth: .infinity)
                .frame(height: 160)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .accessibilityHidden(true)
        }

        PhotosPicker(selection: $selection, matching: .images) {
            Label(
                photoData == nil ? "Choose photo" : "Change photo",
                systemImage: "photo"
            )
        }
        .onChange(of: selection) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    onPick(data)
                }
                selection = nil
            }
        }

        if photoData != nil {
            Button("Remove photo", role: .destructive, action: onRemove)
        }
    }
}

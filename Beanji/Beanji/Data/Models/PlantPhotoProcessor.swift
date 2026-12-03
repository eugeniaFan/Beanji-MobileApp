//
//  PlantPhotoProcessor.swift
//  Beanji
//
//  Prepares a user-picked photo for storage on a plant.
//

import Foundation
import UIKit

// Shrinks a photo and re-encodes it as JPEG. Re-encoding drops EXIF data, including the GPS location.
enum PlantPhotoProcessor {
    static let maxDimension: CGFloat = 1024
    static let maxByteCount = 1_000_000

    // Compression steps tried from best quality down before a photo is rejected.
    private static let qualities: [CGFloat] = [0.8, 0.6, 0.4]

    enum PhotoError: Error {
        case invalidImage
        case tooLarge
    }

    static func process(_ data: Data) throws -> Data {
        guard let image = UIImage(data: data),
              image.size.width > 0, image.size.height > 0
        else {
            throw PhotoError.invalidImage
        }

        let resized = resized(image)

        for quality in qualities {
            guard let jpeg = resized.jpegData(compressionQuality: quality) else {
                throw PhotoError.invalidImage
            }
            if jpeg.count <= maxByteCount {
                return jpeg
            }
        }

        throw PhotoError.tooLarge
    }

    // Scales the longer edge down to maxDimension; smaller images keep their size.
    // The renderer draws the image upright, so the orientation tag is no longer needed.
    private static func resized(_ image: UIImage) -> UIImage {
        let longestEdge = max(image.size.width, image.size.height)
        let factor = min(1, maxDimension / longestEdge)
        let targetSize = CGSize(
            width: (image.size.width * factor).rounded(),
            height: (image.size.height * factor).rounded()
        )

        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = true

        return UIGraphicsImageRenderer(size: targetSize, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
    }
}

import CoreGraphics
import Foundation
import ImageIO
import RealityKit

enum ProductEntityFactoryError: LocalizedError {
    case invalidImage

    var errorDescription: String? {
        "Processed product image is invalid."
    }
}

@MainActor
enum ProductEntityFactory {
    static func makeProductEntity(
        from data: Data,
        targetHeight: Float = 4.2
    ) async throws -> Entity {

        guard
            let source = CGImageSourceCreateWithData(
                data as CFData,
                nil
            ),
            let cgImage =
                CGImageSourceCreateImageAtIndex(
                    source,
                    0,
                    nil
                )
        else {
            throw ProductEntityFactoryError.invalidImage
        }

        let width = Float(cgImage.width)
        let height = Float(cgImage.height)

        guard height > 0 else {
            throw ProductEntityFactoryError.invalidImage
        }

        let aspect = width / height

        let texture = try await TextureResource(
            image: cgImage,
            options: .init(semantic: .color)
        )

        var material = UnlitMaterial(texture: texture)

        material.blending = .transparent(
            opacity: .init(floatLiteral: 1)
        )

        material.opacityThreshold = 0.001

        let plane = ModelEntity(
            mesh: .generatePlane(
                width: targetHeight * aspect,
                height: targetHeight
            ),
            materials: [material]
        )

        plane.name = "ProductImage"

        let root = Entity()
        root.name = "InjectedProduct"
        root.addChild(plane)

        return root
    }
}

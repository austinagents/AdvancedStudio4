import Foundation
import RealityKit
import RealityKitContent
import simd

enum StudioSceneRuntimeError: LocalizedError {
    case missingEntity(String)

    var errorDescription: String? {
        switch self {
        case .missingEntity(let value):
            return "Missing required scene entity: \(value)"
        }
    }
}

@MainActor
final class StudioSceneRuntime {
    let root: Entity
    let productStage: Entity
    let heroTarget: Entity
    let camera: PerspectiveCamera

    private init(
        root: Entity,
        productStage: Entity,
        heroTarget: Entity,
        camera: PerspectiveCamera
    ) {
        self.root = root
        self.productStage = productStage
        self.heroTarget = heroTarget
        self.camera = camera
    }

    static func load() async throws -> StudioSceneRuntime {
        let root = try await Entity(
            named: "SpatialBillboard01",
            in: realityKitContentBundle
        )

        guard let productStage =
                root.findEntity(named: SceneContract.productStage) else {
            throw StudioSceneRuntimeError.missingEntity(
                SceneContract.productStage
            )
        }

        guard let heroTarget =
                root.findEntity(named: SceneContract.heroTarget) else {
            throw StudioSceneRuntimeError.missingEntity(
                SceneContract.heroTarget
            )
        }

        guard let sourceCamera =
                root.findEntity(named: SceneContract.heroCamera) else {
            throw StudioSceneRuntimeError.missingEntity(
                SceneContract.heroCamera
            )
        }

        let camera = PerspectiveCamera()
        camera.name = "RuntimeHeroCamera"

        camera.camera = PerspectiveCameraComponent(
            near: 0.01,
            far: 100,
            fieldOfViewInDegrees: 40,
            fieldOfViewOrientation: .vertical
        )

        camera.transform = sourceCamera.transform

        root.addChild(camera)

        return StudioSceneRuntime(
            root: root,
            productStage: productStage,
            heroTarget: heroTarget,
            camera: camera
        )
    }

    func injectProduct(_ entity: Entity) {
        productStage.children.removeAll()
        productStage.addChild(entity)

        entity.position = .zero
        entity.orientation = simd_quatf(
            angle: 0,
            axis: [0, 1, 0]
        )
        entity.scale = .one
    }
}

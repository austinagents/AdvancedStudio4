import Foundation
import RealityKit
import simd

@MainActor
final class ScenePlaybackController {
    static let duration: TimeInterval = 8
    static let frameRate = 30
    static let frameCount =
        Int(duration * Double(frameRate))

    private let runtime: StudioSceneRuntime
    private let product: Entity

    init(
        runtime: StudioSceneRuntime,
        productRoot: Entity
    ) {
        self.runtime = runtime
        self.product = productRoot
    }

    func apply(frameIndex: Int) {
        let frame = min(
            max(frameIndex, 0),
            Self.frameCount - 1
        )

        let t =
            Float(frame) /
            Float(Self.frameCount - 1)

        let reveal = smoothstep(
            t,
            0.05,
            0.34
        )

        /*
         Critical:
         Uploaded product remains front-facing.
         We NEVER rotate the flat product card.
        */
        product.orientation = simd_quatf(
            angle: 0,
            axis: [0, 1, 0]
        )

        let scale = mix(
            0.72,
            1.0,
            reveal
        )

        product.scale = .init(
            repeating: scale
        )

        product.position = [
            0,
            mix(-0.32, 0, reveal),
            mix(-0.55, 0, reveal)
        ]

        if t > 0.45 {
            product.position.y +=
                sin((t - 0.45) * 10) * 0.018
        }

        let cameraT = smoothstep(
            t,
            0,
            1
        )

        runtime.camera.look(
            at: [0, 0, 0],
            from: [
                mix(-0.45, 0, cameraT),
                mix(0.18, 0, cameraT),
                mix(8.7, 7.1, cameraT)
            ],
            relativeTo: runtime.root
        )
    }

    private func mix(
        _ a: Float,
        _ b: Float,
        _ t: Float
    ) -> Float {
        a + (b - a) * t
    }

    private func smoothstep(
        _ value: Float,
        _ start: Float,
        _ end: Float
    ) -> Float {
        if value <= start { return 0 }
        if value >= end { return 1 }

        let t =
            (value - start) /
            (end - start)

        return t * t * (3 - 2 * t)
    }
}

#if os(macOS)

import AVFoundation
import CoreImage
import Foundation
import Metal
import RealityKit

enum RealityKitVideoExporterError: LocalizedError {
    case noMetalDevice
    case textureCreationFailed
    case pixelBufferPoolMissing
    case pixelBufferCreationFailed
    case writerFailed(String)
    case renderFailed(String)

    var errorDescription: String? {
        switch self {
        case .noMetalDevice:
            return "No Metal device is available."

        case .textureCreationFailed:
            return "Could not create the RealityKit render texture."

        case .pixelBufferPoolMissing:
            return "AVAssetWriter did not create a pixel buffer pool."

        case .pixelBufferCreationFailed:
            return "Could not allocate an export frame."

        case .writerFailed(let message):
            return "Video writer failed: \(message)"

        case .renderFailed(let message):
            return "RealityKit render failed: \(message)"
        }
    }
}

@MainActor
final class RealityKitVideoExporter {

    static let width = 1080
    static let height = 1920
    static let fps = 30
    static let duration: TimeInterval = 8
    static let frameCount = 240

    func export(
        imageData: Data,
        to outputURL: URL,
        progress: @escaping @MainActor (Double) -> Void
    ) async throws {

        try? FileManager.default.removeItem(
            at: outputURL
        )

        guard let device =
                MTLCreateSystemDefaultDevice()
        else {
            throw RealityKitVideoExporterError.noMetalDevice
        }

        /*
         Fresh scene for deterministic export.
        */
        let runtime =
            try await StudioSceneRuntime.load()

        let product =
            try await ProductEntityFactory
                .makeProductEntity(
                    from: imageData
                )

        runtime.injectProduct(product)

        let playback =
            ScenePlaybackController(
                runtime: runtime,
                productRoot: product
            )

        /*
         RealityRenderer renders RealityKit directly
         into a Metal texture.
        */
        let renderer = try RealityRenderer()

        renderer.entities.append(
            runtime.root
        )

        renderer.activeCamera =
            runtime.camera

        /*
         Vertical 1080 × 1920 render target.
        */
        let textureDescriptor =
            MTLTextureDescriptor
                .texture2DDescriptor(
                    pixelFormat: .bgra8Unorm,
                    width: Self.width,
                    height: Self.height,
                    mipmapped: false
                )

        textureDescriptor.usage = [
            .renderTarget,
            .shaderRead
        ]

        textureDescriptor.storageMode = .private

        guard let colorTexture =
                device.makeTexture(
                    descriptor: textureDescriptor
                )
        else {
            throw RealityKitVideoExporterError
                .textureCreationFailed
        }

        let outputDescriptor =
            RealityRenderer.CameraOutput.Descriptor
                .singleProjection(
                    colorTexture: colorTexture
                )

        let cameraOutput =
            try RealityRenderer.CameraOutput(
                outputDescriptor
            )

        /*
         H.264 QuickTime writer.
        */
        let writer = try AVAssetWriter(
            outputURL: outputURL,
            fileType: .mov
        )

        let videoSettings:
            [String: Any] = [
                AVVideoCodecKey:
                    AVVideoCodecType.h264,

                AVVideoWidthKey:
                    Self.width,

                AVVideoHeightKey:
                    Self.height,

                AVVideoCompressionPropertiesKey: [
                    AVVideoAverageBitRateKey:
                        14_000_000,

                    AVVideoExpectedSourceFrameRateKey:
                        Self.fps,

                    AVVideoMaxKeyFrameIntervalKey:
                        Self.fps
                ]
            ]

        let input =
            AVAssetWriterInput(
                mediaType: .video,
                outputSettings: videoSettings
            )

        input.expectsMediaDataInRealTime =
            false

        let attributes:
            [String: Any] = [
                kCVPixelBufferPixelFormatTypeKey
                    as String:
                    Int(kCVPixelFormatType_32BGRA),

                kCVPixelBufferWidthKey
                    as String:
                    Self.width,

                kCVPixelBufferHeightKey
                    as String:
                    Self.height,

                kCVPixelBufferMetalCompatibilityKey
                    as String:
                    true
            ]

        let adaptor =
            AVAssetWriterInputPixelBufferAdaptor(
                assetWriterInput: input,
                sourcePixelBufferAttributes:
                    attributes
            )

        guard writer.canAdd(input)
        else {
            throw RealityKitVideoExporterError
                .writerFailed(
                    "Cannot add video input."
                )
        }

        writer.add(input)

        guard writer.startWriting()
        else {
            throw RealityKitVideoExporterError
                .writerFailed(
                    writer.error?
                        .localizedDescription
                    ?? "Unknown error."
                )
        }

        writer.startSession(
            atSourceTime: .zero
        )

        guard let pool =
                adaptor.pixelBufferPool
        else {
            throw RealityKitVideoExporterError
                .pixelBufferPoolMissing
        }

        let ciContext =
            CIContext(
                mtlDevice: device
            )

        let colorSpace =
            CGColorSpaceCreateDeviceRGB()

        for frame in 0..<Self.frameCount {

            playback.apply(
                frameIndex: frame
            )

            try await renderFrame(
                renderer: renderer,
                cameraOutput: cameraOutput
            )

            var optionalBuffer:
                CVPixelBuffer?

            let status =
                CVPixelBufferPoolCreatePixelBuffer(
                    nil,
                    pool,
                    &optionalBuffer
                )

            guard
                status == kCVReturnSuccess,
                let pixelBuffer =
                    optionalBuffer
            else {
                throw RealityKitVideoExporterError
                    .pixelBufferCreationFailed
            }

            guard let ciImage =
                    CIImage(
                        mtlTexture: colorTexture,
                        options: [
                            .colorSpace:
                                colorSpace
                        ]
                    )
            else {
                throw RealityKitVideoExporterError
                    .renderFailed(
                        "Could not read RealityKit texture."
                    )
            }

            ciContext.render(
                ciImage,
                to: pixelBuffer,
                bounds: CGRect(
                    x: 0,
                    y: 0,
                    width: Self.width,
                    height: Self.height
                ),
                colorSpace: colorSpace
            )

            while !input.isReadyForMoreMediaData {
                try await Task.sleep(
                    nanoseconds: 1_000_000
                )
            }

            let time =
                CMTime(
                    value: CMTimeValue(frame),
                    timescale:
                        CMTimeScale(Self.fps)
                )

            guard adaptor.append(
                pixelBuffer,
                withPresentationTime: time
            )
            else {
                throw RealityKitVideoExporterError
                    .writerFailed(
                        writer.error?
                            .localizedDescription
                        ?? "Could not append frame."
                    )
            }

            progress(
                Double(frame + 1) /
                Double(Self.frameCount)
            )
        }

        input.markAsFinished()

        await writer.finishWriting()

        guard writer.status == .completed
        else {
            throw RealityKitVideoExporterError
                .writerFailed(
                    writer.error?
                        .localizedDescription
                    ?? "Export did not complete."
                )
        }
    }

    private func renderFrame(
        renderer: RealityRenderer,
        cameraOutput:
            RealityRenderer.CameraOutput
    ) async throws {

        try await withCheckedThrowingContinuation {
            (
                continuation:
                    CheckedContinuation<
                        Void,
                        Error
                    >
            ) in

            do {
                try renderer.updateAndRender(
                    deltaTime:
                        1.0 /
                        Double(Self.fps),

                    cameraOutput:
                        cameraOutput,

                    onComplete: { _ in
                        continuation.resume()
                    }
                )
            } catch {
                continuation.resume(
                    throwing: error
                )
            }
        }
    }
}

#endif

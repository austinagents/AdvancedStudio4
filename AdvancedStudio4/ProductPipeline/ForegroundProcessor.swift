import AppKit
import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation
import Vision

enum ForegroundProcessorError: LocalizedError {
    case invalidImage
    case noForeground
    case renderFailed
    case pngEncodingFailed

    var errorDescription: String? {
        switch self {
        case .invalidImage:
            "The imported product image could not be decoded."
        case .noForeground:
            "Apple Vision could not isolate a foreground subject."
        case .renderFailed:
            "The foreground image could not be rendered."
        case .pngEncodingFailed:
            "The processed product could not be encoded as PNG."
        }
    }
}

@MainActor
enum ForegroundProcessor {
    static func removeBackground(from data: Data) async throws -> Data {
        guard
            let nsImage = NSImage(data: data),
            let cgImage = cgImage(from: nsImage)
        else {
            throw ForegroundProcessorError.invalidImage
        }

        let request = VNGenerateForegroundInstanceMaskRequest()
        let handler = VNImageRequestHandler(
            cgImage: cgImage,
            orientation: .up,
            options: [:]
        )

        try handler.perform([request])

        guard let observation = request.results?.first else {
            throw ForegroundProcessorError.noForeground
        }

        let allInstances = observation.allInstances

        guard !allInstances.isEmpty else {
            throw ForegroundProcessorError.noForeground
        }

        let maskedBuffer = try observation.generateMaskedImage(
            ofInstances: allInstances,
            from: handler,
            croppedToInstancesExtent: false
        )

        let ciImage = CIImage(cvPixelBuffer: maskedBuffer)
        let context = CIContext(options: [
            .useSoftwareRenderer: false
        ])

        let colorSpace = CGColorSpaceCreateDeviceRGB()

        guard let outputCG = context.createCGImage(
            ciImage,
            from: ciImage.extent,
            format: .RGBA8,
            colorSpace: colorSpace
        ) else {
            throw ForegroundProcessorError.renderFailed
        }

        let bitmap = NSBitmapImageRep(cgImage: outputCG)

        guard let pngData = bitmap.representation(
            using: .png,
            properties: [:]
        ) else {
            throw ForegroundProcessorError.pngEncodingFailed
        }

        return pngData
    }

    private static func cgImage(from image: NSImage) -> CGImage? {
        var rect = CGRect(
            origin: .zero,
            size: image.size
        )

        return image.cgImage(
            forProposedRect: &rect,
            context: nil,
            hints: nil
        )
    }
}

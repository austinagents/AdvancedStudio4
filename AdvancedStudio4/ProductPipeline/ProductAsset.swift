import Foundation

struct ProductAsset: Identifiable, Sendable {
    let id = UUID()
    let originalImageData: Data
    let processedImageData: Data
    let sourceFilename: String?
    let createdAt: Date

    init(
        originalImageData: Data,
        processedImageData: Data,
        sourceFilename: String? = nil,
        createdAt: Date = .now
    ) {
        self.originalImageData = originalImageData
        self.processedImageData = processedImageData
        self.sourceFilename = sourceFilename
        self.createdAt = createdAt
    }
}

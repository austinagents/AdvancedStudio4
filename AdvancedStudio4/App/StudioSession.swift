import Foundation
import Observation

@MainActor
@Observable
final class StudioSession {
    enum ImportState: Equatable {
        case empty
        case loading
        case processing
        case ready
        case failed(String)
    }

    var importState: ImportState = .empty
    var originalImageData: Data?
    var processedImageData: Data?
    var importedFilename: String?

    var activeImageData: Data? {
        processedImageData ?? originalImageData
    }

    func beginImport() {
        importState = .loading
    }

    func beginBackgroundRemoval() {
        importState = .processing
    }

    func finishBackgroundRemoval(data: Data) {
        processedImageData = data
        importState = .ready
    }

    func finishImport(data: Data, filename: String?) {
        originalImageData = data
        processedImageData = nil
        importedFilename = filename
        importState = .ready
    }

    func failImport(_ message: String) {
        originalImageData = nil
        processedImageData = nil
        importedFilename = nil
        importState = .failed(message)
    }

    func reset() {
        originalImageData = nil
        processedImageData = nil
        importedFilename = nil
        importState = .empty
    }
}

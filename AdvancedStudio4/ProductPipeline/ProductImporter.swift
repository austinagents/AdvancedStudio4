import Foundation

enum ProductImportError: LocalizedError {
    case unsupportedImage
    case emptyData

    var errorDescription: String? {
        switch self {
        case .unsupportedImage:
            "The selected file could not be loaded as an image."
        case .emptyData:
            "The selected image contained no usable data."
        }
    }
}

enum ProductImporter {
    static func validate(_ data: Data?) throws -> Data {
        guard let data else {
            throw ProductImportError.unsupportedImage
        }

        guard !data.isEmpty else {
            throw ProductImportError.emptyData
        }

        return data
    }
}

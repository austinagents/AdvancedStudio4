import SwiftUI

struct ProductPreview: View {
    let imageData: Data

    var body: some View {
        Group {
#if os(macOS)
            if let image = NSImage(data: imageData) {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFit()
            } else {
                invalidImage
            }
#else
            if let image = UIImage(data: imageData) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
            } else {
                invalidImage
            }
#endif
        }
    }

    private var invalidImage: some View {
        ContentUnavailableView(
            "Invalid image",
            systemImage: "photo.badge.exclamationmark"
        )
    }
}

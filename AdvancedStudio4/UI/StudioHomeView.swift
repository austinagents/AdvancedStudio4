import SwiftUI
import UniformTypeIdentifiers

#if os(macOS)
import AppKit
#endif

struct StudioHomeView: View {

    @State private var session =
        StudioSession()

    @State private var showingImporter =
        false

    @State private var productStageReady =
        false

    @State private var playbackReady =
        false

    @State private var exportProgress:
        Double = 0

    @State private var exporting =
        false

    @State private var exportComplete =
        false

    @State private var exportError:
        String?

    var body: some View {

        NavigationStack {

            VStack(spacing: 22) {

                header

                if let data =
                    session.activeImageData {

                    workspace(data)

                } else {

                    emptyState
                }
            }
            .padding(24)
        }
        .fileImporter(
            isPresented:
                $showingImporter,
            allowedContentTypes:
                [.image],
            allowsMultipleSelection:
                false
        ) { result in

            importFile(result)
        }
    }

    private var header: some View {

        HStack {

            VStack(
                alignment: .leading
            ) {

                Text(
                    "CGI Product Studio"
                )
                .font(
                    .title2.bold()
                )

                Text(
                    "Upload → isolate → animate → export"
                )
                .foregroundStyle(
                    .secondary
                )
            }

            Spacer()

            if session.activeImageData != nil {

                Button(
                    "Remove Product",
                    role: .destructive
                ) {
                    session.reset()
                    productStageReady =
                        false
                    playbackReady =
                        false
                    exportComplete =
                        false
                    exportProgress =
                        0
                }
            }
        }
    }

    private var emptyState: some View {

        ContentUnavailableView {

            Label(
                "Upload Product",
                systemImage:
                    "shippingbox"
            )

        } description: {

            Text(
                "Choose a product image from your Mac."
            )

        } actions: {

            Button(
                "Choose Product Image"
            ) {
                showingImporter =
                    true
            }
            .buttonStyle(
                .borderedProminent
            )
        }
    }

    private func workspace(
        _ data: Data
    ) -> some View {

        HStack(
            alignment: .top,
            spacing: 24
        ) {

            VStack(
                alignment: .leading,
                spacing: 12
            ) {

                Text(
                    "Preview"
                )
                .font(.headline)

                ScenePreviewView(
                    imageData:
                        session
                            .processedImageData
                        ?? data,

                    onProductInjected: {
                        productStageReady =
                            true
                    },

                    onPlaybackReady: {
                        playbackReady =
                            true
                    }
                )
                .frame(
                    width: 430,
                    height: 640
                )
                .background(
                    .black.opacity(0.25)
                )
                .clipShape(
                    RoundedRectangle(
                        cornerRadius: 20
                    )
                )
            }

            Divider()

            VStack(
                spacing: 14
            ) {

                status(
                    "1. Product import",
                    true
                )

                status(
                    "2. Background removal",
                    session
                        .processedImageData
                    != nil
                )

                status(
                    "3. ProductStage injection",
                    productStageReady
                )

                status(
                    "4. Scene playback",
                    playbackReady
                )

                status(
                    "5. Vertical video export",
                    exportComplete
                )

                Spacer()

                if exporting {

                    ProgressView(
                        value:
                            exportProgress
                    )

                    Text(
                        "\(Int(exportProgress * 100))%"
                    )
                    .monospacedDigit()

                } else {

                    Button {
                        exportVideo()

                    } label: {

                        Label(
                            "Export 1080 × 1920 MOV",
                            systemImage:
                                "square.and.arrow.up"
                        )
                    }
                    .buttonStyle(
                        .borderedProminent
                    )
                    .disabled(
                        !playbackReady
                    )
                }

                if let exportError {

                    Text(exportError)
                        .foregroundStyle(
                            .red
                        )
                }
            }
            .frame(
                maxWidth: .infinity
            )
        }
    }

    private func status(
        _ title: String,
        _ complete: Bool
    ) -> some View {

        HStack {

            Text(title)

            Spacer()

            Text(
                complete
                ? "Complete"
                : "Pending"
            )
            .foregroundStyle(
                .secondary
            )
        }
        .padding()
        .background(
            .quaternary.opacity(0.4)
        )
        .clipShape(
            RoundedRectangle(
                cornerRadius: 12
            )
        )
    }

    private func importFile(
        _ result:
            Result<[URL], Error>
    ) {

        do {
            guard let url =
                    try result
                        .get()
                        .first
            else {
                return
            }

            let scoped =
                url
                    .startAccessingSecurityScopedResource()

            defer {
                if scoped {
                    url.stopAccessingSecurityScopedResource()
                }
            }

            let raw =
                try Data(
                    contentsOf: url
                )

            let validated =
                try ProductImporter
                    .validate(raw)

            session.finishImport(
                data: validated,
                filename:
                    url.lastPathComponent
            )

            Task {
                do {
                    session
                        .beginBackgroundRemoval()

                    let cutout =
                        try await
                        ForegroundProcessor
                            .removeBackground(
                                from:
                                    validated
                            )

                    session
                        .finishBackgroundRemoval(
                            data: cutout
                        )

                } catch {
                    session.failImport(
                        error.localizedDescription
                    )
                }
            }

        } catch {

            session.failImport(
                error.localizedDescription
            )
        }
    }

    private func exportVideo() {

#if os(macOS)

        guard let data =
                session
                    .processedImageData
                ?? session
                    .originalImageData
        else {
            return
        }

        let panel =
            NSSavePanel()

        panel.allowedContentTypes =
            [.quickTimeMovie]

        panel.nameFieldStringValue =
            "AdvancedStudio4-CGI-Ad.mov"

        guard panel.runModal() ==
                .OK,
              let url =
                panel.url
        else {
            return
        }

        exporting = true
        exportComplete =
            false
        exportError =
            nil
        exportProgress =
            0

        Task { @MainActor in

            do {
                let exporter =
                    RealityKitVideoExporter()

                try await exporter.export(
                    imageData: data,
                    to: url
                ) { progress in
                    exportProgress =
                        progress
                }

                exporting =
                    false
                exportComplete =
                    true

                NSWorkspace.shared
                    .activateFileViewerSelecting(
                        [url]
                    )

            } catch {

                exporting =
                    false
                exportError =
                    error.localizedDescription
            }
        }

#endif
    }
}

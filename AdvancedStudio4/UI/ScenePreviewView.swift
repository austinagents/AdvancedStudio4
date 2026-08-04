import Combine
import RealityKit
import SwiftUI

struct ScenePreviewView: View {
    let imageData: Data

    let onProductInjected: () -> Void
    let onPlaybackReady: () -> Void

    @State private var runtime:
        StudioSceneRuntime?

    @State private var playback:
        ScenePlaybackController?

    @State private var frameIndex = 0
    @State private var isPlaying = false

    @State private var errorMessage:
        String?

    private let timer =
        Timer.publish(
            every:
                1.0 /
                Double(
                    ScenePlaybackController
                        .frameRate
                ),
            on: .main,
            in: .common
        )
        .autoconnect()

    var body: some View {
        VStack(spacing: 12) {

            Group {
                if let runtime {

                    RealityView { content in
                        content.add(
                            runtime.root
                        )

                        content.camera =
                            .virtual

                    } update: { content in

                        playback?
                            .apply(
                                frameIndex:
                                    frameIndex
                            )

                        content.camera =
                            .virtual
                    }

                } else if let errorMessage {

                    ContentUnavailableView(
                        "Scene failed",
                        systemImage:
                            "exclamationmark.triangle",
                        description:
                            Text(errorMessage)
                    )

                } else {

                    ProgressView(
                        "Loading scene…"
                    )
                }
            }
            .frame(
                maxWidth: .infinity,
                maxHeight: .infinity
            )

            if playback != nil {

                HStack(spacing: 16) {

                    Button {
                        frameIndex = 0

                        playback?
                            .apply(
                                frameIndex: 0
                            )

                    } label: {
                        Image(
                            systemName:
                                "backward.end.fill"
                        )
                    }

                    Button {
                        isPlaying.toggle()

                    } label: {
                        Image(
                            systemName:
                                isPlaying
                                ? "pause.fill"
                                : "play.fill"
                        )
                    }
                    .buttonStyle(
                        .borderedProminent
                    )

                    Text(
                        String(
                            format:
                                "%.1f / 8.0",
                            Double(frameIndex)
                            /
                            Double(
                                ScenePlaybackController
                                    .frameRate
                            )
                        )
                    )
                    .monospacedDigit()
                }
            }
        }
        .task {
            await load()
        }
        .onReceive(timer) { _ in

            guard isPlaying else {
                return
            }

            if frameIndex >=
                ScenePlaybackController
                    .frameCount - 1 {

                frameIndex = 0

            } else {

                frameIndex += 1
            }
        }
    }

    @MainActor
    private func load() async {

        do {
            let runtime =
                try await
                StudioSceneRuntime.load()

            let product =
                try await
                ProductEntityFactory
                    .makeProductEntity(
                        from: imageData
                    )

            runtime.injectProduct(
                product
            )

            let playback =
                ScenePlaybackController(
                    runtime: runtime,
                    productRoot: product
                )

            self.runtime = runtime
            self.playback = playback

            playback.apply(
                frameIndex: 0
            )

            onProductInjected()
            onPlaybackReady()

        } catch {
            errorMessage =
                error.localizedDescription
        }
    }
}

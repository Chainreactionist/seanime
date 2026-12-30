import AVKit
import SwiftUI
import UIKit

struct PlaybackSession: Identifiable {
    let id = UUID()
    let animeTitle: String
    let episodeNumber: Int
    let episodeTitle: String
    let sources: [OnlineStreamVideoSource]
}

struct NativeVideoPlayerSheet: View {
    let session: PlaybackSession
    @Environment(\.dismiss) private var dismiss

    @State private var selectedSourceIndex: Int = 0
    @State private var player: AVPlayer?

    private var currentSource: OnlineStreamVideoSource? {
        guard session.sources.indices.contains(selectedSourceIndex) else { return session.sources.first }
        return session.sources[selectedSourceIndex]
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()

                if let player {
                    AVPlayerControllerRepresentable(player: player)
                        .ignoresSafeArea()
                } else {
                    VStack(spacing: 12) {
                        ProgressView().tint(.white)
                        Text("Loading stream…")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Ep \(session.episodeNumber) • \(session.animeTitle)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Done") {
                        player?.pause()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        if session.sources.count > 1 {
                            Section("Quality / Server") {
                                ForEach(Array(session.sources.enumerated()), id: \.element.id) { idx, src in
                                    Button {
                                        selectedSourceIndex = idx
                                        loadStream(src)
                                    } label: {
                                        Label(
                                            src.displayLabel.isEmpty ? "Source \(idx + 1)" : src.displayLabel,
                                            systemImage: idx == selectedSourceIndex ? "checkmark" : "play.circle"
                                        )
                                    }
                                }
                            }
                        }

                        if let urlStr = currentSource?.url {
                            Section("External Players") {
                                Button {
                                    openExternal(scheme: "vlc-x-callback://x-callback-url/stream?url=", rawURL: urlStr)
                                } label: {
                                    Label("Open in VLC", systemImage: "film")
                                }
                                Button {
                                    openExternal(scheme: "outplayer://", rawURL: urlStr)
                                } label: {
                                    Label("Open in Outplayer", systemImage: "play.rectangle")
                                }
                                Button {
                                    openExternal(scheme: "infuse://x-callback-url/play?url=", rawURL: urlStr)
                                } label: {
                                    Label("Open in Infuse", systemImage: "tv")
                                }
                                Button {
                                    UIPasteboard.general.string = urlStr
                                } label: {
                                    Label("Copy Stream URL", systemImage: "doc.on.doc")
                                }
                            }
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
            .onAppear {
                if let first = currentSource {
                    loadStream(first)
                }
            }
            .onDisappear {
                player?.pause()
                player = nil
            }
        }
    }

    private func loadStream(_ source: OnlineStreamVideoSource) {
        player?.pause()
        guard let url = URL(string: source.url) else { return }

        var options: [String: Any] = [:]
        if let headers = source.headers, !headers.isEmpty {
            options["AVURLAssetHTTPHeaderFieldsKey"] = headers
        }
        let asset = AVURLAsset(url: url, options: options.isEmpty ? nil : options)
        let item = AVPlayerItem(asset: asset)
        let newPlayer = AVPlayer(playerItem: item)
        newPlayer.allowsExternalPlayback = true
        self.player = newPlayer
        newPlayer.play()
    }

    private func openExternal(scheme: String, rawURL: String) {
        let encoded = rawURL.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? rawURL
        if let target = URL(string: scheme + encoded) {
            UIApplication.shared.open(target)
        }
    }
}

private struct AVPlayerControllerRepresentable: UIViewControllerRepresentable {
    let player: AVPlayer

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let vc = AVPlayerViewController()
        vc.player = player
        vc.allowsPictureInPicturePlayback = true
        vc.canStartPictureInPictureAutomaticallyFromInline = true
        vc.entersFullScreenWhenPlaybackBegins = false
        vc.exitsFullScreenWhenPlaybackEnds = false
        return vc
    }

    func updateUIViewController(_ uiViewController: AVPlayerViewController, context: Context) {
        if uiViewController.player !== player {
            uiViewController.player = player
        }
    }
}

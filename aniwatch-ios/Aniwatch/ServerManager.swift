import AVFoundation
import AniwatchCore
import Foundation
import UIKit

@MainActor
final class ServerManager: ObservableObject {
    enum Phase: Equatable {
        case starting
        case ready
        case failed(String)
    }

    static let host = "127.0.0.1"
    static let port = 43212
    static let keepAliveKey = "aniwatch.backgroundKeepAlive"

    @Published private(set) var phase: Phase = .starting
    @Published private(set) var statusMessage: String = "Starting Aniwatch server…"
    @Published private(set) var startedAt: Date?
    @Published private(set) var serverVersion: String?
    @Published var backgroundKeepAlive: Bool {
        didSet {
            UserDefaults.standard.set(backgroundKeepAlive, forKey: Self.keepAliveKey)
            configureAudioSession()
        }
    }

    let serverURL: URL = URL(string: "http://\(ServerManager.host):\(ServerManager.port)")!

    private var didStartGoServer = false
    private var audioPlayer: AVAudioPlayer?
    private var readinessTask: Task<Void, Never>?

    private let probeSession: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 1.5
        config.timeoutIntervalForResource = 2.0
        config.waitsForConnectivity = false
        return URLSession(configuration: config)
    }()

    var dataDirURL: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return docs.appendingPathComponent("aniwatch-data", isDirectory: true)
    }

    var cacheDirURL: URL {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first!
        return caches.appendingPathComponent("aniwatch-cache", isDirectory: true)
    }

    var configURL: URL {
        dataDirURL.appendingPathComponent("config.toml")
    }

    var crashDirURL: URL {
        dataDirURL.appendingPathComponent("crash", isDirectory: true)
    }

    var logsDirURL: URL {
        dataDirURL.appendingPathComponent("logs", isDirectory: true)
    }

    init() {
        self.backgroundKeepAlive = UserDefaults.standard.bool(forKey: Self.keepAliveKey)
    }

    func startIfNeeded() {
        guard !didStartGoServer else {
            if phase != .ready {
                beginReadinessPolling()
            }
            return
        }

        phase = .starting
        statusMessage = "Preparing local storage…"

        do {
            try ensureDirectoriesAndConfig()
        } catch {
            phase = .failed("Could not prepare local storage: \(error.localizedDescription)")
            return
        }

        configureAudioSession()

        didStartGoServer = true
        startedAt = Date()
        statusMessage = "Starting Aniwatch server…"

        let dataPath = dataDirURL.path
        let cachePath = cacheDirURL.path
        let crashPath = crashDirURL.path
        let port = Self.port

        DispatchQueue.global(qos: .userInitiated).async {
            MobileEnableCrashRecording(crashPath)
            MobileStartServer(dataPath, cachePath, port)

            Thread.detachNewThread {
                let reason = MobileWaitForFailure()
                Task { @MainActor [weak self] in
                    self?.handleGoServerFailure(reason)
                }
            }
        }

        beginReadinessPolling()
    }

    func retryStartup() {
        if case .failed = phase {
            didStartGoServer = false
        }
        startIfNeeded()
    }

    func installStarterProviders() async -> Int {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let count = MobileInstallStarterProviders()
                continuation.resume(returning: count)
            }
        }
    }

    func handleDidBecomeActive() {
        configureAudioSession()
        guard didStartGoServer else { return }
        Task {
            let alive = await probeServerStatus()
            if alive {
                if phase != .ready {
                    phase = .ready
                }
            } else if phase == .ready {
                phase = .starting
                statusMessage = "Reconnecting to local server…"
                beginReadinessPolling()
            }
        }
    }

    func handleDidEnterBackground() {
        if backgroundKeepAlive {
            startSilentAudioIfNeeded()
        }
    }

    func readRecentLogs(maxBytes: Int = 16_384) -> String {
        guard let entries = try? FileManager.default.contentsOfDirectory(
            at: logsDirURL,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else {
            return "No server logs yet."
        }

        let sorted = entries.sorted { lhs, rhs in
            let lDate = (try? lhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            let rDate = (try? rhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            return lDate > rDate
        }

        guard let latest = sorted.first, let data = try? Data(contentsOf: latest) else {
            return "No server logs yet."
        }

        let slice = data.count > maxBytes ? data.suffix(maxBytes) : data
        let text = String(decoding: slice, as: UTF8.self)
        return "[\(latest.lastPathComponent)]\n\(text)"
    }

    func readCrashReports() -> String {
        guard let entries = try? FileManager.default.contentsOfDirectory(
            at: crashDirURL,
            includingPropertiesForKeys: [.contentModificationDateKey, .fileSizeKey],
            options: [.skipsHiddenFiles]
        ) else {
            return "No crash reports."
        }

        let nonEmpty = entries
            .filter { ((try? $0.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0) > 0 }
            .sorted { lhs, rhs in
                let lDate = (try? lhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                let rDate = (try? rhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                return lDate > rDate
            }

        guard let latest = nonEmpty.first, let text = try? String(contentsOf: latest, encoding: .utf8) else {
            return "No crash reports."
        }

        return "[\(latest.lastPathComponent)]\n\(text)"
    }

    private func handleGoServerFailure(_ reason: String) {
        readinessTask?.cancel()
        didStartGoServer = false
        stopSilentAudio()
        let cleaned = reason.trimmingCharacters(in: .whitespacesAndNewlines)
        phase = .failed(cleaned.isEmpty ? "The local Aniwatch server stopped unexpectedly." : cleaned)
    }

    private func beginReadinessPolling() {
        readinessTask?.cancel()
        readinessTask = Task { [weak self] in
            guard let self else { return }
            let deadline = Date().addingTimeInterval(35)

            while !Task.isCancelled && Date() < deadline {
                if await self.probeServerStatus() {
                    self.phase = .ready
                    self.statusMessage = "Running on \(Self.host):\(Self.port)"
                    return
                }
                try? await Task.sleep(nanoseconds: 250_000_000)
            }

            if !Task.isCancelled && self.phase != .ready {
                self.phase = .failed("Timed out waiting for the local Aniwatch server on port \(Self.port).")
            }
        }
    }

    private func probeServerStatus() async -> Bool {
        let statusURL = serverURL.appendingPathComponent("api/v1/status")
        var request = URLRequest(url: statusURL)
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        request.timeoutInterval = 1.5

        do {
            let (data, response) = try await probeSession.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                return false
            }
            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let payload = json["data"] as? [String: Any],
               let version = payload["version"] as? String {
                serverVersion = version
            }
            return true
        } catch {
            return false
        }
    }

    private func ensureDirectoriesAndConfig() throws {
        let fm = FileManager.default
        try fm.createDirectory(at: dataDirURL, withIntermediateDirectories: true)
        try fm.createDirectory(at: cacheDirURL, withIntermediateDirectories: true)
        try fm.createDirectory(at: crashDirURL, withIntermediateDirectories: true)

        if !fm.fileExists(atPath: configURL.path) {
            try Self.defaultConfig.write(to: configURL, atomically: true, encoding: .utf8)
        }
    }

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        do {
            if backgroundKeepAlive {
                try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
                try session.setActive(true)
                startSilentAudioIfNeeded()
            } else {
                stopSilentAudio()
                try session.setCategory(.playback, mode: .moviePlayback, options: [])
                try session.setActive(true)
            }
        } catch {
            // Non-fatal on Simulator or restricted audio environments
        }
    }

    private func startSilentAudioIfNeeded() {
        guard audioPlayer?.isPlaying != true else { return }
        let audioURL = cacheDirURL.appendingPathComponent("aniwatch-silence.wav")
        do {
            if !FileManager.default.fileExists(atPath: audioURL.path) {
                try FileManager.default.createDirectory(at: cacheDirURL, withIntermediateDirectories: true)
                try Self.silentWavData().write(to: audioURL)
            }
            let player = try AVAudioPlayer(contentsOf: audioURL)
            player.numberOfLoops = -1
            player.volume = 0.0
            player.prepareToPlay()
            player.play()
            audioPlayer = player
        } catch {
            // Keep-alive audio is best-effort
        }
    }

    private func stopSilentAudio() {
        audioPlayer?.stop()
        audioPlayer = nil
    }

    private static func silentWavData() -> Data {
        var data = Data()
        let sampleRate: UInt32 = 8000
        let channels: UInt16 = 1
        let bitsPerSample: UInt16 = 16
        let durationSeconds: UInt32 = 1
        let blockAlign = channels * bitsPerSample / 8
        let byteRate = sampleRate * UInt32(blockAlign)
        let dataSize = sampleRate * durationSeconds * UInt32(blockAlign)

        func appendAscii(_ value: String) {
            data.append(value.data(using: .ascii)!)
        }
        func appendUInt16(_ value: UInt16) {
            var le = value.littleEndian
            withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
        }
        func appendUInt32(_ value: UInt32) {
            var le = value.littleEndian
            withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
        }

        appendAscii("RIFF")
        appendUInt32(36 + dataSize)
        appendAscii("WAVE")
        appendAscii("fmt ")
        appendUInt32(16)
        appendUInt16(1)
        appendUInt16(channels)
        appendUInt32(sampleRate)
        appendUInt32(byteRate)
        appendUInt16(blockAlign)
        appendUInt16(bitsPerSample)
        appendAscii("data")
        appendUInt32(dataSize)
        data.append(Data(repeating: 0, count: Int(dataSize)))
        return data
    }

    private static var defaultConfig: String {
        """
        version = ''

        [server]
        host = '\(host)'
        port = \(port)
        offline = false
        useBinaryPath = false
        systray = false
        password = ''
        secureMode = 'lax'

        [database]
        name = 'seanime'

        [web]
        assetDir = '$SEANIME_DATA_DIR/assets'

        [logs]
        dir = '$SEANIME_DATA_DIR/logs'

        [cache]
        dir = '$SEANIME_DATA_DIR/cache'
        transcodeDir = '$SEANIME_DATA_DIR/cache/transcode'

        [offline]
        dir = '$SEANIME_DATA_DIR/offline'
        assetDir = '$SEANIME_DATA_DIR/offline/assets'

        [manga]
        downloadDir = '$SEANIME_DATA_DIR/manga'
        localDir = '$SEANIME_DATA_DIR/manga-local'

        [extensions]
        dir = '$SEANIME_DATA_DIR/extensions'

        [experimental]
        builtintorrentclient = true
        """
    }
}

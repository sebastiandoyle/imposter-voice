import SwiftUI
import AVFoundation

// Stores a single frame of animation data (solo mode - single amplitude)
struct AnimationFrame {
    let timestamp: TimeInterval
    let amplitude: CGFloat
    let expressionState: ExpressionState?
}

// Stores a frame with per-player amplitudes (multiplayer mode)
struct MultiplayerAnimationFrame {
    let timestamp: TimeInterval
    let amplitudes: [Int: CGFloat]  // slot index -> amplitude
    let expressionStates: [Int: ExpressionState]?  // slot index -> expression state
}

// Stores all data needed to render a video
struct RecordingData {
    let frames: [AnimationFrame]
    let multiplayerFrames: [MultiplayerAnimationFrame]
    let duration: TimeInterval
    let players: [PlayerData]
    let selectedPlayerIndex: Int
    let audioURL: URL?
    let isMultiplayer: Bool

    // Solo mode initializer
    init(frames: [AnimationFrame], duration: TimeInterval, players: [PlayerData], selectedPlayerIndex: Int, audioURL: URL?) {
        self.frames = frames
        self.multiplayerFrames = []
        self.duration = duration
        self.players = players
        self.selectedPlayerIndex = selectedPlayerIndex
        self.audioURL = audioURL
        self.isMultiplayer = false
    }

    // Multiplayer mode initializer
    init(multiplayerFrames: [MultiplayerAnimationFrame], duration: TimeInterval, players: [PlayerData], selectedPlayerIndex: Int, audioURL: URL?) {
        self.frames = []
        self.multiplayerFrames = multiplayerFrames
        self.duration = duration
        self.players = players
        self.selectedPlayerIndex = selectedPlayerIndex
        self.audioURL = audioURL
        self.isMultiplayer = true
    }
}

// Player info needed for rendering
struct PlayerData {
    let name: String
    let faceColor: Color
    let word: String
    let isImposter: Bool
}

// Captures animation data during recording
class RecordingSession: ObservableObject {
    @Published var isRecording = false
    @Published var recordingDuration: TimeInterval = 0

    private var frames: [AnimationFrame] = []
    private var multiplayerFrames: [MultiplayerAnimationFrame] = []
    private var startTime: Date?
    private var durationTimer: Timer?
    private var captureTimer: Timer?

    private var players: [PlayerData] = []
    private var selectedPlayerIndex: Int = 0
    private var isMultiplayerMode: Bool = false

    private let captureInterval: TimeInterval = 1.0 / 30.0 // 30 fps
    private let maxDuration: TimeInterval = 60.0

    // MARK: - Solo Mode Recording

    func startRecording(players: [PlayerData], selectedIndex: Int, amplitudeProvider: @escaping () -> CGFloat, expressionProvider: @escaping () -> ExpressionState?) {
        guard !isRecording else { return }

        self.players = players
        self.selectedPlayerIndex = selectedIndex
        self.frames = []
        self.multiplayerFrames = []
        self.startTime = Date()
        self.recordingDuration = 0
        self.isRecording = true
        self.isMultiplayerMode = false

        // Timer to update duration display
        durationTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self = self, let start = self.startTime else { return }
            self.recordingDuration = Date().timeIntervalSince(start)

            if self.recordingDuration >= self.maxDuration {
                // Will be stopped by caller
            }
        }

        // Timer to capture amplitude and expression at 30fps
        captureTimer = Timer.scheduledTimer(withTimeInterval: captureInterval, repeats: true) { [weak self] _ in
            guard let self = self, let start = self.startTime else { return }
            let timestamp = Date().timeIntervalSince(start)
            let amplitude = amplitudeProvider()
            let expressionState = expressionProvider()

            self.frames.append(AnimationFrame(timestamp: timestamp, amplitude: amplitude, expressionState: expressionState))
        }
    }

    // MARK: - Multiplayer Mode Recording

    func startMultiplayerRecording(players: [PlayerData], selectedIndex: Int, amplitudeProvider: @escaping () -> [Int: CGFloat], expressionProvider: @escaping () -> [Int: ExpressionState]?) {
        guard !isRecording else { return }

        self.players = players
        self.selectedPlayerIndex = selectedIndex
        self.frames = []
        self.multiplayerFrames = []
        self.startTime = Date()
        self.recordingDuration = 0
        self.isRecording = true
        self.isMultiplayerMode = true

        // Timer to update duration display
        durationTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self = self, let start = self.startTime else { return }
            self.recordingDuration = Date().timeIntervalSince(start)

            if self.recordingDuration >= self.maxDuration {
                // Will be stopped by caller
            }
        }

        // Timer to capture all player amplitudes and expressions at 30fps
        captureTimer = Timer.scheduledTimer(withTimeInterval: captureInterval, repeats: true) { [weak self] _ in
            guard let self = self, let start = self.startTime else { return }
            let timestamp = Date().timeIntervalSince(start)
            let amplitudes = amplitudeProvider()
            let expressionStates = expressionProvider()

            self.multiplayerFrames.append(MultiplayerAnimationFrame(timestamp: timestamp, amplitudes: amplitudes, expressionStates: expressionStates))
        }
    }

    // MARK: - Stop Recording

    func stopRecording(audioURL: URL?) -> RecordingData {
        isRecording = false

        durationTimer?.invalidate()
        durationTimer = nil
        captureTimer?.invalidate()
        captureTimer = nil

        let duration = recordingDuration

        if isMultiplayerMode {
            return RecordingData(
                multiplayerFrames: multiplayerFrames,
                duration: duration,
                players: players,
                selectedPlayerIndex: selectedPlayerIndex,
                audioURL: audioURL
            )
        } else {
            return RecordingData(
                frames: frames,
                duration: duration,
                players: players,
                selectedPlayerIndex: selectedPlayerIndex,
                audioURL: audioURL
            )
        }
    }
}

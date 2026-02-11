import SwiftUI

struct Player: Identifiable {
    let id = UUID()
    let name: String
    let faceColor: Color
    let word: String
    let isImposter: Bool

    var asPlayerData: PlayerData {
        PlayerData(name: name, faceColor: faceColor, word: word, isImposter: isImposter)
    }
}

struct ContentView: View {
    @StateObject private var audioManager = AudioInputManager()
    @StateObject private var recordingSession = RecordingSession()
    @StateObject private var videoRenderer = VideoRenderer()
    @StateObject private var expressionManager = ExpressionManager()
    @State private var selectedPlayerIndex: Int? = nil
    @State private var players: [Player] = []
    @State private var showShareSheet = false

    // Timer for updating expression state
    @State private var expressionUpdateTimer: Timer?

    // Design colors
    private let backgroundColor = Color(hex: "0F0F23")
    private let primaryColor = Color(hex: "6366F1")

    // Secret words pool
    private let secretWords = [
        "BANANA", "ELEPHANT", "PIZZA", "GUITAR", "ROCKET",
        "PENGUIN", "RAINBOW", "VOLCANO", "TREASURE", "UNICORN",
        "PANCAKE", "DINOSAUR", "SURFBOARD", "ASTRONAUT", "CHOCOLATE",
        "FIREWORK", "WATERFALL", "BUTTERFLY", "LIGHTNING", "MUSHROOM"
    ]

    // Player face colors
    private let faceColors: [Color] = [
        Color(hex: "F97316"),  // Orange
        Color(hex: "22C55E"),  // Green
        Color(hex: "3B82F6"),  // Blue
        Color(hex: "EC4899")   // Pink
    ]

    private let playerNames = ["Alex", "Jordan", "Sam", "Riley"]

    var body: some View {
        ZStack {
            // Background
            backgroundColor.ignoresSafeArea()

            VStack(spacing: 20) {
                // Header
                Text("IMPOSTER VOICE CALL")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .tracking(2)
                    .padding(.top, 20)

                // Instruction text
                if selectedPlayerIndex == nil {
                    Text("Tap to select which player you are")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.white.opacity(0.6))
                        .transition(.opacity)
                } else if recordingSession.isRecording {
                    Text("Recording... speak to animate!")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(Color(hex: "EF4444"))
                        .transition(.opacity)
                } else if videoRenderer.isRendering {
                    Text(videoRenderer.statusText.isEmpty
                        ? "Creating video... \(Int(videoRenderer.progress * 100))%"
                        : videoRenderer.statusText)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(primaryColor)
                        .transition(.opacity)
                } else {
                    Text("Speak to animate your character!")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(primaryColor)
                        .transition(.opacity)
                }

                Spacer()

                // 2x2 Grid of players - words hidden during gameplay
                VStack(spacing: 12) {
                    HStack(spacing: 12) {
                        playerCard(at: 0)
                        playerCard(at: 1)
                    }
                    HStack(spacing: 12) {
                        playerCard(at: 2)
                        playerCard(at: 3)
                    }
                }
                .padding(.horizontal, 16)

                Spacer()

                // Footer with Record button
                VStack(spacing: 12) {
                    if selectedPlayerIndex != nil && !videoRenderer.isRendering {
                        RecordButton(
                            isRecording: recordingSession.isRecording,
                            duration: recordingSession.recordingDuration
                        ) {
                            toggleRecording()
                        }
                        .transition(.scale.combined(with: .opacity))
                    }

                    if videoRenderer.isRendering {
                        ProgressView(value: videoRenderer.progress)
                            .progressViewStyle(LinearProgressViewStyle(tint: primaryColor))
                            .frame(width: 200)
                    }

                    if !audioManager.hasPermission && selectedPlayerIndex != nil && !recordingSession.isRecording {
                        Button(action: {
                            audioManager.requestPermission()
                        }) {
                            Text("Enable Microphone")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 20)
                                .padding(.vertical, 10)
                                .background(primaryColor)
                                .cornerRadius(20)
                        }
                    }

                    Text(footerText)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.white.opacity(0.4))
                        .padding(.bottom, 30)
                }
            }
        }
        .onAppear {
            setupGame()
        }
        .onDisappear {
            stopExpressionUpdates()
        }
        .animation(.easeInOut(duration: 0.3), value: selectedPlayerIndex)
        .animation(.easeInOut(duration: 0.3), value: recordingSession.isRecording)
        .animation(.easeInOut(duration: 0.3), value: videoRenderer.isRendering)
        .sheet(isPresented: $showShareSheet) {
            if let videoURL = videoRenderer.renderedVideoURL {
                ShareSheet(activityItems: [videoURL])
            }
        }
    }

    private var footerText: String {
        if selectedPlayerIndex == nil {
            return "Tap a player to begin"
        } else if recordingSession.isRecording {
            return "Recording with audio"
        } else if videoRenderer.isRendering {
            return "Rendering video..."
        } else {
            return "Real Mic Input Mode"
        }
    }

    @ViewBuilder
    private func playerCard(at index: Int) -> some View {
        if index < players.count {
            let player = players[index]
            let isSelected = selectedPlayerIndex == index
            let isSpeaking = isSelected && audioManager.currentAmplitude > 0.05

            // Use expression manager for selected player, neutral for others
            let expressionState = isSelected ? expressionManager.currentState : ExpressionState.forType(.neutral)

            PlayerCard(
                name: player.name,
                faceColor: player.faceColor,
                isSpeaking: isSpeaking,
                expressionState: expressionState,
                word: player.word,
                isImposter: player.isImposter,
                isSelected: isSelected,
                showWord: false  // Always hide words in the live UI
            )
            .onTapGesture {
                if !recordingSession.isRecording && !videoRenderer.isRendering {
                    selectPlayer(at: index)
                }
            }
        }
    }

    private func selectPlayer(at index: Int) {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
            if selectedPlayerIndex == index {
                selectedPlayerIndex = nil
                audioManager.stopListening()
                stopExpressionUpdates()
            } else {
                selectedPlayerIndex = index
                if audioManager.hasPermission {
                    audioManager.startListening()
                    startExpressionUpdates()
                } else {
                    audioManager.requestPermission()
                }
            }
        }
    }

    private func startExpressionUpdates() {
        // Update expression manager at ~30fps
        expressionUpdateTimer = Timer.scheduledTimer(withTimeInterval: 1.0/30.0, repeats: true) { [weak expressionManager, weak audioManager] _ in
            guard let manager = expressionManager, let audio = audioManager else { return }
            let amplitude = audio.currentAmplitude
            let isSpeaking = amplitude > 0.05
            manager.update(amplitude: amplitude, isSpeaking: isSpeaking)
        }
    }

    private func stopExpressionUpdates() {
        expressionUpdateTimer?.invalidate()
        expressionUpdateTimer = nil
    }

    private func toggleRecording() {
        if recordingSession.isRecording {
            // Stop recording
            let audioURL = audioManager.stopRecordingAudio()
            let recordingData = recordingSession.stopRecording(audioURL: audioURL)

            // Render video from recorded data
            videoRenderer.renderVideo(from: recordingData) { videoURL in
                if videoURL != nil {
                    showShareSheet = true
                }
                // Restart normal listening
                audioManager.startListening()
                startExpressionUpdates()
            }
        } else {
            // Start recording
            guard let selectedIndex = selectedPlayerIndex else { return }

            // Stop normal listening, start recording audio
            audioManager.stopListening()
            stopExpressionUpdates()
            audioManager.startRecordingAudio()

            // Restart expression updates for recording
            startExpressionUpdates()

            // Start capturing animation data with expression provider
            let playerData = players.map { $0.asPlayerData }
            recordingSession.startRecording(
                players: playerData,
                selectedIndex: selectedIndex,
                amplitudeProvider: { [weak audioManager] in
                    audioManager?.currentAmplitude ?? 0
                },
                expressionProvider: { [weak expressionManager] in
                    expressionManager?.currentState
                }
            )
        }
    }

    private func setupGame() {
        let secretWord = secretWords.randomElement() ?? "SECRET"
        let imposterIndex = Int.random(in: 0..<4)

        players = (0..<4).map { index in
            Player(
                name: playerNames[index],
                faceColor: faceColors[index],
                word: index == imposterIndex ? "IMPOSTER" : secretWord,
                isImposter: index == imposterIndex
            )
        }
    }
}

// Share sheet for sharing the recorded video
struct ShareSheet: UIViewControllerRepresentable {
    let activityItems: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

#Preview {
    ContentView()
}

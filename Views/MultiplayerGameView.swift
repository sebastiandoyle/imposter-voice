import SwiftUI

struct MultiplayerGameView: View {
    @EnvironmentObject var agoraManager: AgoraManager
    @Environment(\.dismiss) var dismiss

    @StateObject private var recordingSession = RecordingSession()
    @StateObject private var videoRenderer = VideoRenderer()
    @State private var showShareSheet = false
    @State private var showLeaveConfirm = false
    @State private var showGameStartOverlay = true
    @State private var gameReady = false
    @State private var lastRoundNumber = 1

    // Timer state
    private let roundDuration = 30
    private let countdownVisible = 5
    @State private var timeRemaining = 30
    @State private var roundTimer: Timer?
    @State private var roundStartTime: Date?
    @State private var roundEnded = false

    // Expression managers - one per player slot
    @StateObject private var expressionManager0 = ExpressionManager()
    @StateObject private var expressionManager1 = ExpressionManager()
    @StateObject private var expressionManager2 = ExpressionManager()
    @StateObject private var expressionManager3 = ExpressionManager()

    // Timer for updating expression states
    @State private var expressionUpdateTimer: Timer?
    @State private var expressionTick = 0  // Incremented by timer to trigger re-render

    // Design colors
    private let backgroundColor = Color(hex: "0F0F23")
    private let primaryColor = Color(hex: "6366F1")
    private let imposterRed = Color(hex: "EF4444")
    private let successGreen = Color(hex: "22C55E")

    var body: some View {
        ZStack {
            backgroundColor.ignoresSafeArea()

            // Show results phase or playing phase
            if agoraManager.roomState?.gamePhase == .results {
                ResultsView(
                    onNextRound: { agoraManager.startNextRound() },
                    onReturnToLobby: { agoraManager.returnToLobby() }
                )
                .environmentObject(agoraManager)
            } else {
                playingPhaseContent
            }

            // Countdown overlay (last 5 seconds)
            if !showGameStartOverlay && agoraManager.roomState?.gamePhase == .playing && timeRemaining <= countdownVisible && timeRemaining > 0 {
                Color.black.opacity(0.3)
                    .ignoresSafeArea()

                Text("\(timeRemaining)")
                    .font(.system(size: 120, weight: .black, design: .rounded))
                    .foregroundColor(imposterRed)
                    .shadow(color: imposterRed.opacity(0.5), radius: 20)
                    .transition(.scale.combined(with: .opacity))
                    .animation(.easeOut(duration: 0.3), value: timeRemaining)
            }
        }
        .overlay {
            // Game start animation overlay
            if showGameStartOverlay {
                GameStartOverlay(
                    isImposter: agoraManager.roomState?.isLocalImposter ?? false,
                    secretWord: agoraManager.roomState?.localWord ?? "???",
                    wordReady: agoraManager.roomState?.localWord != nil,
                    onComplete: {
                        withAnimation(.easeOut(duration: 0.5)) {
                            showGameStartOverlay = false
                        }
                        gameReady = true
                        startExpressionUpdates()
                        startRoundTimer()
                    }
                )
                .transition(.opacity)
                .zIndex(100)
            }
        }
        .navigationBarBackButtonHidden(true)
        .onAppear {
            // Only start expression updates after overlay completes
        }
        .onDisappear {
            stopExpressionUpdates()
            stopRoundTimer()
        }
        .animation(.easeInOut(duration: 0.3), value: recordingSession.isRecording)
        .animation(.easeInOut(duration: 0.3), value: videoRenderer.isRendering)
        .sheet(isPresented: $showShareSheet) {
            if let videoURL = videoRenderer.renderedVideoURL {
                ShareSheet(activityItems: [videoURL])
            }
        }
        .alert("Leave Game?", isPresented: $showLeaveConfirm) {
            Button("Leave", role: .destructive) {
                leaveGame()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Are you sure you want to leave the game?")
        }
        .onChange(of: agoraManager.roomState?.gamePhase) { newPhase in
            if newPhase == .lobby {
                // Host returned to lobby
                dismiss()
            } else if newPhase == .results {
                // Stop timer when results shown
                stopRoundTimer()
            }
        }
        .onChange(of: agoraManager.roomState?.roundNumber) { newRoundNumber in
            // Show overlay again for new round
            if let roundNumber = newRoundNumber, roundNumber > lastRoundNumber {
                lastRoundNumber = roundNumber
                showGameStartOverlay = true
                timeRemaining = roundDuration
                roundStartTime = nil
                roundEnded = false
            }
        }
        .onChange(of: agoraManager.isConnected) { isConnected in
            // Dismiss if disconnected from room
            if !isConnected {
                dismiss()
            }
        }
    }

    // MARK: - Playing Phase Content

    @ViewBuilder
    private var playingPhaseContent: some View {
        VStack(spacing: 20) {
            // Header
            HStack {
                Button(action: { showLeaveConfirm = true }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 24))
                        .foregroundColor(.white.opacity(0.5))
                }

                Spacer()

                VStack(spacing: 2) {
                    Text("ROUND \(agoraManager.roomState?.roundNumber ?? 1)")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.4))
                        .tracking(2)

                    Text("IMPOSTER VOICE CALL")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .tracking(1)
                }

                Spacer()

                // Room code badge
                Text(agoraManager.roomState?.roomCode ?? "")
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .foregroundColor(.white.opacity(0.6))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        Capsule()
                            .fill(Color.white.opacity(0.1))
                    )
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)

            // Your word (only you see it)
            if let word = agoraManager.roomState?.localWord {
                VStack(spacing: 4) {
                    Text(agoraManager.roomState?.isLocalImposter == true ? "YOU ARE THE" : "YOUR WORD")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.white.opacity(0.5))
                        .tracking(2)

                    Text(word)
                        .font(.system(size: 24, weight: .black, design: .rounded))
                        .foregroundColor(agoraManager.roomState?.isLocalImposter == true ? imposterRed : .white)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 8)
                        .background(
                            Capsule()
                                .fill(agoraManager.roomState?.isLocalImposter == true
                                    ? imposterRed.opacity(0.2)
                                    : Color.white.opacity(0.1))
                                .overlay(
                                    Capsule()
                                        .stroke(agoraManager.roomState?.isLocalImposter == true
                                            ? imposterRed.opacity(0.5)
                                            : successGreen.opacity(0.5), lineWidth: 1)
                                )
                        )
                }
            }

            // Vote progress indicator
            voteProgressIndicator

            Spacer()

            // 2x2 Grid of players (tappable for voting)
            playerGrid
                .padding(.horizontal, 16)

            Spacer()

            // Footer with Record button
            VStack(spacing: 12) {
                if !videoRenderer.isRendering {
                    RecordButton(
                        isRecording: recordingSession.isRecording,
                        duration: recordingSession.recordingDuration
                    ) {
                        toggleRecording()
                    }
                    .transition(.scale.combined(with: .opacity))
                }

                if videoRenderer.isRendering {
                    VStack(spacing: 8) {
                        Text(videoRenderer.statusText.isEmpty
                            ? "Creating video... \(Int(videoRenderer.progress * 100))%"
                            : videoRenderer.statusText)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(primaryColor)

                        ProgressView(value: videoRenderer.progress)
                            .progressViewStyle(LinearProgressViewStyle(tint: primaryColor))
                            .frame(width: 200)
                    }
                }

                Text(footerText)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.white.opacity(0.4))
                    .padding(.bottom, 30)
            }
        }
    }

    // MARK: - Vote Progress Indicator

    @ViewBuilder
    private var voteProgressIndicator: some View {
        if let roomState = agoraManager.roomState {
            let voteCount = roomState.voteCount
            let totalPlayers = roomState.players.count
            let localHasVoted = roomState.hasVoted(roomState.localUserId)

            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    Text("Votes: \(voteCount)/\(totalPlayers)")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.white.opacity(0.6))

                    HStack(spacing: 4) {
                        ForEach(roomState.players, id: \.id) { player in
                            Circle()
                                .fill(roomState.hasVoted(player.id) ? successGreen : Color.white.opacity(0.3))
                                .frame(width: 8, height: 8)
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    Capsule()
                        .fill(Color.white.opacity(0.1))
                )

                Text(localHasVoted ? "Waiting for others to vote..." : "Tap a player to vote for the imposter!")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.white.opacity(0.4))
            }
        }
    }

    // MARK: - Timer Functions

    private func startRoundTimer() {
        roundStartTime = Date()
        roundEnded = false
        timeRemaining = roundDuration

        roundTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [self] _ in
            guard let startTime = roundStartTime else { return }

            let elapsed = Int(Date().timeIntervalSince(startTime))
            let remaining = max(0, roundDuration - elapsed)

            DispatchQueue.main.async {
                self.timeRemaining = remaining

                // Auto-end round when timer expires (host only, once per round)
                if remaining == 0 && !self.roundEnded {
                    if self.agoraManager.roomState?.isHost == true {
                        self.roundEnded = true
                        self.agoraManager.endRound()
                    }
                }
            }
        }
    }

    private func stopRoundTimer() {
        roundTimer?.invalidate()
        roundTimer = nil
    }

    // MARK: - Expression Management

    private func expressionManager(forSlot slot: Int) -> ExpressionManager {
        switch slot {
        case 0: return expressionManager0
        case 1: return expressionManager1
        case 2: return expressionManager2
        case 3: return expressionManager3
        default: return expressionManager0
        }
    }

    private func startExpressionUpdates() {
        // Capture expression managers explicitly to avoid closure issues with struct self
        let em0 = expressionManager0
        let em1 = expressionManager1
        let em2 = expressionManager2
        let em3 = expressionManager3

        // Update all expression managers at ~30fps
        expressionUpdateTimer = Timer.scheduledTimer(withTimeInterval: 1.0/30.0, repeats: true) { [weak agoraManager] _ in
            guard let manager = agoraManager else { return }

            // Run on main thread since we're updating @Published properties
            DispatchQueue.main.async {
                for slot in 0..<4 {
                    let amplitude = manager.amplitude(forSlot: slot)
                    let isSpeaking = amplitude > 0.05

                    switch slot {
                    case 0: em0.update(amplitude: amplitude, isSpeaking: isSpeaking)
                    case 1: em1.update(amplitude: amplitude, isSpeaking: isSpeaking)
                    case 2: em2.update(amplitude: amplitude, isSpeaking: isSpeaking)
                    case 3: em3.update(amplitude: amplitude, isSpeaking: isSpeaking)
                    default: break
                    }
                }
            }
        }
    }

    private func stopExpressionUpdates() {
        expressionUpdateTimer?.invalidate()
        expressionUpdateTimer = nil
    }

    private func getAllExpressionStates() -> [Int: ExpressionState] {
        var states: [Int: ExpressionState] = [:]
        for slot in 0..<4 {
            states[slot] = expressionManager(forSlot: slot).currentState
        }
        return states
    }

    // MARK: - Subviews

    @ViewBuilder
    private var statusText: some View {
        if recordingSession.isRecording {
            Text("Recording... speak to animate!")
        } else if videoRenderer.isRendering {
            Text(videoRenderer.statusText)
        } else {
            Text("Everyone can hear you! Speak to animate.")
        }
    }

    private var footerText: String {
        if recordingSession.isRecording {
            return "Recording all players"
        } else if videoRenderer.isRendering {
            return "Rendering video..."
        } else {
            return "Multiplayer Voice Chat"
        }
    }

    @ViewBuilder
    private var playerGrid: some View {
        // Read expression states directly to ensure SwiftUI observes changes
        let state0 = expressionManager0.currentState
        let state1 = expressionManager1.currentState
        let state2 = expressionManager2.currentState
        let state3 = expressionManager3.currentState

        VStack(spacing: 12) {
            HStack(spacing: 12) {
                playerCard(atSlot: 0, expressionState: state0)
                playerCard(atSlot: 1, expressionState: state1)
            }
            HStack(spacing: 12) {
                playerCard(atSlot: 2, expressionState: state2)
                playerCard(atSlot: 3, expressionState: state3)
            }
        }
    }

    @ViewBuilder
    private func playerCard(atSlot slot: Int, expressionState: ExpressionState) -> some View {
        if let player = agoraManager.roomState?.players.first(where: { $0.slotIndex == slot }),
           let roomState = agoraManager.roomState {
            let amplitude = agoraManager.amplitude(forSlot: slot)
            let isSpeaking = amplitude > 0.05
            let isLocal = player.id == roomState.localUserId
            let localVoteTarget = roomState.votes[roomState.localUserId]
            let isVotedFor = localVoteTarget == player.id
            let playerHasVoted = roomState.hasVoted(player.id)

            Button(action: {
                handleVote(targetUserId: player.id)
            }) {
                playerCardContent(
                    player: player,
                    roomState: roomState,
                    expressionState: expressionState,
                    isSpeaking: isSpeaking,
                    isLocal: isLocal,
                    isVotedFor: isVotedFor,
                    playerHasVoted: playerHasVoted
                )
            }
            .disabled(isLocal)
            .buttonStyle(PlainButtonStyle())
            .animation(.easeOut(duration: 0.1), value: isVotedFor)
        } else {
            // Empty slot placeholder
            VStack {
                Circle()
                    .stroke(Color.white.opacity(0.1), style: StrokeStyle(lineWidth: 2, dash: [8, 4]))
                    .frame(width: 70, height: 70)

                Text("Empty")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.white.opacity(0.2))
            }
            .padding(16)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 20)
                    .fill(Color(hex: "1E1E3F"))
            )
        }
    }

    // MARK: - Player Card Content

    @ViewBuilder
    private func playerCardContent(
        player: RemotePlayer,
        roomState: RoomState,
        expressionState: ExpressionState,
        isSpeaking: Bool,
        isLocal: Bool,
        isVotedFor: Bool,
        playerHasVoted: Bool
    ) -> some View {
        let cardFillColor = isVotedFor ? imposterRed.opacity(0.15) : Color(hex: "1E1E3F")
        let borderColor = cardBorderColor(isLocal: isLocal, isVotedFor: isVotedFor, isSpeaking: isSpeaking)
        let borderWidth: CGFloat = (isLocal || isVotedFor) ? 2 : 1
        let shadowColor = cardShadowColor(isLocal: isLocal, isSpeaking: isSpeaking)
        let shadowRadius: CGFloat = (isLocal || isSpeaking) ? 12 : 0

        VStack(spacing: 8) {
            voteBadge(
                isVotedFor: isVotedFor,
                playerHasVoted: playerHasVoted,
                isLocal: isLocal,
                roomState: roomState
            )

            AnimatedFace(
                faceColor: player.faceColor,
                expressionState: expressionState,
                isSpeaking: isSpeaking,
                size: 70
            )

            HStack(spacing: 4) {
                Text(player.name)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.white)

                if isLocal {
                    Text("YOU")
                        .font(.system(size: 8, weight: .black))
                        .foregroundColor(.white)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 2)
                        .background(successGreen)
                        .cornerRadius(4)
                }
            }

            Text(isSpeaking ? "Speaking" : " ")
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(primaryColor)
        }
        .padding(12)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(cardFillColor)
                .overlay(
                    RoundedRectangle(cornerRadius: 20)
                        .stroke(borderColor, lineWidth: borderWidth)
                )
                .shadow(color: shadowColor, radius: shadowRadius)
        )
    }

    @ViewBuilder
    private func voteBadge(isVotedFor: Bool, playerHasVoted: Bool, isLocal: Bool, roomState: RoomState) -> some View {
        if isVotedFor {
            Text("YOUR VOTE")
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(imposterRed)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    Capsule()
                        .fill(imposterRed.opacity(0.2))
                        .overlay(Capsule().stroke(imposterRed.opacity(0.5), lineWidth: 1))
                )
        } else if playerHasVoted {
            Text("VOTED")
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(successGreen)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    Capsule()
                        .fill(successGreen.opacity(0.2))
                        .overlay(Capsule().stroke(successGreen.opacity(0.5), lineWidth: 1))
                )
        } else if isLocal {
            let localWord = roomState.localWord ?? "???"
            let isImposter = roomState.isLocalImposter
            let badgeColor = isImposter ? imposterRed : Color.white
            let badgeFill = isImposter ? imposterRed.opacity(0.2) : Color.white.opacity(0.1)
            let badgeStroke = isImposter ? imposterRed.opacity(0.5) : Color.white.opacity(0.2)

            Text(localWord)
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(badgeColor)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    Capsule()
                        .fill(badgeFill)
                        .overlay(Capsule().stroke(badgeStroke, lineWidth: 1))
                )
        } else {
            Text("???")
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(.white.opacity(0.3))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    Capsule()
                        .fill(Color.white.opacity(0.05))
                        .overlay(Capsule().stroke(Color.white.opacity(0.1), lineWidth: 1))
                )
        }
    }

    private func cardBorderColor(isLocal: Bool, isVotedFor: Bool, isSpeaking: Bool) -> Color {
        if isLocal { return successGreen }
        if isVotedFor { return imposterRed }
        if isSpeaking { return primaryColor.opacity(0.5) }
        return Color.white.opacity(0.1)
    }

    private func cardShadowColor(isLocal: Bool, isSpeaking: Bool) -> Color {
        if isLocal { return successGreen.opacity(0.3) }
        if isSpeaking { return primaryColor.opacity(0.4) }
        return .clear
    }

    // MARK: - Voting Action

    private func handleVote(targetUserId: UInt) {
        guard let roomState = agoraManager.roomState else { return }
        let localId = roomState.localUserId

        // Can't vote for yourself or vote twice
        guard targetUserId != localId else { return }
        guard !roomState.hasVoted(localId) else { return }

        agoraManager.submitVote(targetUserId: targetUserId)
    }

    // MARK: - Actions

    private func toggleRecording() {
        if recordingSession.isRecording {
            stopRecording()
        } else {
            startRecording()
        }
    }

    private func startRecording() {
        guard let roomState = agoraManager.roomState,
              let localSlot = roomState.localSlotIndex else { return }

        // Start Agora audio recording
        agoraManager.startRecordingAudio()

        // Build player data from room state
        let playerData = (0..<4).map { slot -> PlayerData in
            if let player = roomState.players.first(where: { $0.slotIndex == slot }) {
                // Determine the word for this player in the video
                let word: String
                if player.id == roomState.imposterUserId {
                    word = "IMPOSTER"
                } else {
                    word = roomState.secretWord ?? "???"
                }
                return PlayerData(
                    name: player.name,
                    faceColor: player.faceColor,
                    word: word,
                    isImposter: player.id == roomState.imposterUserId
                )
            } else {
                return PlayerData(
                    name: "Empty",
                    faceColor: Color.gray,
                    word: "???",
                    isImposter: false
                )
            }
        }

        // Start recording with multiplayer amplitude and expression providers
        recordingSession.startMultiplayerRecording(
            players: playerData,
            selectedIndex: localSlot,
            amplitudeProvider: { [weak agoraManager] in
                guard let manager = agoraManager else { return [:] }
                var amplitudes: [Int: CGFloat] = [:]
                for slot in 0..<4 {
                    amplitudes[slot] = manager.amplitude(forSlot: slot)
                }
                return amplitudes
            },
            expressionProvider: { [self] in
                return self.getAllExpressionStates()
            }
        )
    }

    private func stopRecording() {
        let audioURL = agoraManager.stopRecordingAudio()
        let recordingData = recordingSession.stopRecording(audioURL: audioURL)

        // Render video with multiplayer data
        videoRenderer.renderMultiplayerVideo(from: recordingData) { videoURL in
            if videoURL != nil {
                showShareSheet = true
            }
        }
    }

    private func leaveGame() {
        stopExpressionUpdates()
        agoraManager.leaveRoom()
        dismiss()
    }
}

#Preview {
    MultiplayerGameView()
        .environmentObject(AgoraManager())
}

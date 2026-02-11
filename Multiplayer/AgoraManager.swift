import SwiftUI
import AgoraRtcKit

// MARK: - Voice Effects

/// Random voice effects applied to outgoing audio so everyone sounds different
enum VoiceEffect: CaseIterable {
    case uncle      // Deep uncle voice
    case oldMan     // Old man
    case boy        // Young boy
    case sister     // Sister voice
    case girl       // Girl voice
    case pigKing    // Wobbly/bouncy cartoon
    case hulk       // Deep hulk
    case robot      // Robot-like 3D voice

    var agoraPreset: AgoraAudioEffectPreset {
        switch self {
        case .uncle: return .voiceChangerEffectUncle
        case .oldMan: return .voiceChangerEffectOldMan
        case .boy: return .voiceChangerEffectBoy
        case .sister: return .voiceChangerEffectSister
        case .girl: return .voiceChangerEffectGirl
        case .pigKing: return .voiceChangerEffectPigKin
        case .hulk: return .voiceChangerEffectHulk
        case .robot: return .roomAcous3DVoice
        }
    }

    var displayName: String {
        switch self {
        case .uncle: return "Uncle"
        case .oldMan: return "Old Man"
        case .boy: return "Boy"
        case .sister: return "Sister"
        case .girl: return "Girl"
        case .pigKing: return "Pig King"
        case .hulk: return "Hulk"
        case .robot: return "Robot"
        }
    }
}

/// Manages Agora SDK for real-time voice chat and game state sync
class AgoraManager: NSObject, ObservableObject {
    // MARK: - Published State
    @Published var roomState: RoomState?
    @Published var playerAmplitudes: [UInt: CGFloat] = [:]  // Per-player voice levels
    @Published var isConnected = false
    @Published var connectionError: String?
    @Published var isRecordingAudio = false
    @Published var isQuickMatching = false
    @Published var currentVoiceEffect: VoiceEffect?  // Voice effect applied to outgoing audio

    // MARK: - Private Properties
    private var agoraKit: AgoraRtcEngineKit?
    private var dataStreamId: Int = 0
    private var localPlayerName: String = ""
    private var localFaceColorHex: String = ""
    private var isHosting: Bool = false  // Track if we're creating vs joining
    private var allConnectedUIDs: Set<UInt> = []  // Track all UIDs for auto-host determination
    private var autoStartTimer: Timer?

    // Audio recording
    private var recordingURL: URL?

    // Secret words pool (same as solo mode)
    private let secretWords = [
        "BANANA", "ELEPHANT", "PIZZA", "GUITAR", "ROCKET",
        "PENGUIN", "RAINBOW", "VOLCANO", "TREASURE", "UNICORN",
        "PANCAKE", "DINOSAUR", "SURFBOARD", "ASTRONAUT", "CHOCOLATE",
        "FIREWORK", "WATERFALL", "BUTTERFLY", "LIGHTNING", "MUSHROOM"
    ]

    // MARK: - Initialization

    override init() {
        super.init()
        initializeAgora()
    }

    deinit {
        leaveRoom()
        AgoraRtcEngineKit.destroy()
    }

    private func initializeAgora() {
        let config = AgoraRtcEngineConfig()
        config.appId = AgoraConfig.appId

        agoraKit = AgoraRtcEngineKit.sharedEngine(with: config, delegate: self)

        // Configure for voice only (no video)
        agoraKit?.setChannelProfile(.communication)
        agoraKit?.enableAudio()
        agoraKit?.disableVideo()

        // Enable volume indication for all speakers
        agoraKit?.enableAudioVolumeIndication(
            AgoraConfig.volumeIndicationInterval,
            smooth: AgoraConfig.volumeIndicationSmooth,
            reportVad: true
        )

        // Set audio profile for voice effects (musicHighQuality required for voice changer effects)
        agoraKit?.setAudioProfile(.musicHighQuality)
    }

    /// Apply a random voice effect to outgoing audio
    private func applyRandomVoiceEffect() {
        let effect = VoiceEffect.allCases.randomElement()!
        let result = agoraKit?.setAudioEffectPreset(effect.agoraPreset) ?? -1

        DispatchQueue.main.async {
            self.currentVoiceEffect = effect
        }

        if result == 0 {
            print("✅ Applied voice effect: \(effect.displayName)")
        } else {
            print("❌ Failed to apply voice effect: \(effect.displayName), error: \(result)")
        }
    }

    // MARK: - Room Management

    /// Create a new room as host
    func createRoom(playerName: String) -> String {
        let roomCode = generateRoomCode()
        let channel = channelName(for: roomCode)

        isHosting = true  // We're creating the room
        localPlayerName = playerName
        localFaceColorHex = multiplayerFaceColors[0]  // Host gets first color

        // Join the Agora channel
        let options = AgoraRtcChannelMediaOptions()
        options.publishMicrophoneTrack = true
        options.autoSubscribeAudio = true

        agoraKit?.joinChannel(
            byToken: nil,  // No token for testing (use token for production)
            channelId: channel,
            uid: 0,  // Let Agora assign a UID
            mediaOptions: options
        )

        return roomCode
    }

    /// Join an existing room
    func joinRoom(code: String, playerName: String) {
        let channel = channelName(for: code)

        isHosting = false  // We're joining an existing room
        localPlayerName = playerName
        // Color will be assigned based on slot

        let options = AgoraRtcChannelMediaOptions()
        options.publishMicrophoneTrack = true
        options.autoSubscribeAudio = true

        agoraKit?.joinChannel(
            byToken: nil,
            channelId: channel,
            uid: 0,
            mediaOptions: options
        )
    }

    /// Join quick match queue - random matchmaking with strangers
    func joinQuickMatch(playerName: String) {
        isQuickMatching = true
        isHosting = false  // Will be determined dynamically based on lowest UID
        localPlayerName = playerName
        allConnectedUIDs = []

        let options = AgoraRtcChannelMediaOptions()
        options.publishMicrophoneTrack = true
        options.autoSubscribeAudio = true

        agoraKit?.joinChannel(
            byToken: nil,
            channelId: AgoraConfig.quickMatchChannel,
            uid: 0,  // Let Agora assign a UID
            mediaOptions: options
        )
    }

    /// Leave the current room
    func leaveRoom() {
        _ = stopRecordingAudio()
        autoStartTimer?.invalidate()
        autoStartTimer = nil
        agoraKit?.setAudioEffectPreset(.off)  // Clear voice effect
        agoraKit?.leaveChannel(nil)

        DispatchQueue.main.async {
            self.roomState = nil
            self.playerAmplitudes = [:]
            self.isConnected = false
            self.connectionError = nil
            self.isHosting = false
            self.isQuickMatching = false
            self.allConnectedUIDs = []
            self.currentVoiceEffect = nil
        }
    }

    // MARK: - Game Actions (Host Only)

    /// Start the game - assigns secret word and imposter
    func startGame() {
        guard let roomState = roomState, roomState.isHost else { return }
        guard roomState.players.count >= 2 else { return }

        let secretWord = secretWords.randomElement() ?? "SECRET"
        let imposterIndex = Int.random(in: 0..<roomState.players.count)
        let imposterUserId = roomState.players[imposterIndex].id

        // Update local state
        DispatchQueue.main.async {
            self.roomState?.secretWord = secretWord
            self.roomState?.imposterUserId = imposterUserId
            self.roomState?.gamePhase = .playing
        }

        // Broadcast to all players
        let message = GameMessage.gameStarted(secretWord: secretWord, imposterUserId: imposterUserId)
        sendMessage(message)
    }

    /// Return to lobby
    func returnToLobby() {
        guard let roomState = roomState, roomState.isHost else { return }

        DispatchQueue.main.async {
            self.roomState?.gamePhase = .lobby
            self.roomState?.secretWord = nil
            self.roomState?.imposterUserId = nil
            self.roomState?.votes = [:]
        }

        // Sync state to all players
        sendStateSync()
    }

    // MARK: - Voting Actions

    /// Submit a vote for the imposter (any player, during playing phase)
    func submitVote(targetUserId: UInt) {
        guard let roomState = roomState else { return }
        guard roomState.gamePhase == .playing else { return }

        let localId = roomState.localUserId

        // Can't vote for yourself
        guard targetUserId != localId else { return }

        // Can't vote twice
        guard !roomState.hasVoted(localId) else { return }

        // Update local state
        DispatchQueue.main.async {
            self.roomState?.addVote(voterId: localId, targetId: targetUserId)
        }

        // Broadcast the vote
        let message = GameMessage.vote(voterId: localId, targetId: targetUserId)
        sendMessage(message)

        // If host and all votes are in, automatically end the round
        if roomState.isHost && roomState.allPlayersVoted() {
            endRound()
        }
    }

    /// End the round and calculate results (host only)
    func endRound() {
        guard let roomState = roomState, roomState.isHost else { return }
        guard roomState.gamePhase == .playing else { return }
        guard let imposterUserId = roomState.imposterUserId else { return }

        // Calculate vote results
        let voteResults = calculateVoteResults()
        let imposterCaught = voteResults.imposterCaught
        let roundScores = voteResults.roundScores

        // Apply round scores to total
        var newTotalScores = roomState.playerScores
        for (playerId, score) in roundScores {
            newTotalScores[playerId] = (newTotalScores[playerId] ?? 0) + score
        }

        // Update local state
        DispatchQueue.main.async {
            self.roomState?.playerScores = newTotalScores
            self.roomState?.gamePhase = .results
        }

        // Convert scores to string keys for JSON compatibility
        var roundScoresStr: [String: Int] = [:]
        var totalScoresStr: [String: Int] = [:]
        for (key, value) in roundScores { roundScoresStr[String(key)] = value }
        for (key, value) in newTotalScores { totalScoresStr[String(key)] = value }

        // Broadcast results
        let message = GameMessage.roundResults(
            imposterUserId: imposterUserId,
            imposterCaught: imposterCaught,
            scores: roundScoresStr,
            totalScores: totalScoresStr
        )
        sendMessage(message)
    }

    /// Calculate vote results
    private func calculateVoteResults() -> (imposterCaught: Bool, roundScores: [UInt: Int]) {
        guard let roomState = roomState else { return (false, [:]) }

        // Count votes for each player
        var voteCounts: [UInt: Int] = [:]
        for targetId in roomState.votes.values {
            voteCounts[targetId] = (voteCounts[targetId] ?? 0) + 1
        }

        // Find most voted player
        var mostVotedId: UInt? = nil
        var maxVotes = 0
        var hasTie = false

        for (playerId, count) in voteCounts {
            if count > maxVotes {
                maxVotes = count
                mostVotedId = playerId
                hasTie = false
            } else if count == maxVotes {
                hasTie = true
            }
        }

        // Determine if imposter was caught (majority vote, no tie)
        let imposterCaught = !hasTie && mostVotedId == roomState.imposterUserId

        // Calculate round scores
        var roundScores: [UInt: Int] = [:]

        if imposterCaught {
            // Each player who voted for the imposter gets +1 point
            for (voterId, targetId) in roomState.votes {
                if targetId == roomState.imposterUserId {
                    roundScores[voterId] = 1
                }
            }
        } else {
            // Imposter escapes - imposter gets +2 points
            if let imposterUserId = roomState.imposterUserId {
                roundScores[imposterUserId] = 2
            }
        }

        return (imposterCaught, roundScores)
    }

    /// Start next round (host only)
    func startNextRound() {
        guard let roomState = roomState, roomState.isHost else { return }
        guard roomState.gamePhase == .results else { return }

        // Pick new word and imposter
        let secretWord = secretWords.randomElement() ?? "SECRET"
        let imposterIndex = Int.random(in: 0..<roomState.players.count)
        let imposterUserId = roomState.players[imposterIndex].id
        let nextRoundNumber = roomState.roundNumber + 1

        // Update local state
        DispatchQueue.main.async {
            self.roomState?.secretWord = secretWord
            self.roomState?.imposterUserId = imposterUserId
            self.roomState?.gamePhase = .playing
            self.roomState?.votes = [:]
            self.roomState?.roundNumber = nextRoundNumber
        }

        // Broadcast
        let message = GameMessage.nextRound(
            secretWord: secretWord,
            imposterUserId: imposterUserId,
            roundNumber: nextRoundNumber
        )
        sendMessage(message)
    }

    // MARK: - Audio Recording

    func startRecordingAudio() {
        let tempDir = FileManager.default.temporaryDirectory
        recordingURL = tempDir.appendingPathComponent("imposter_agora_\(UUID().uuidString).aac")

        guard let url = recordingURL else { return }

        let config = AgoraAudioRecordingConfiguration()
        config.filePath = url.path
        config.quality = .high
        config.recordingChannel = 2  // Stereo to capture all participants
        config.sampleRate = 48000

        agoraKit?.startAudioRecording(withConfig: config)

        DispatchQueue.main.async {
            self.isRecordingAudio = true
        }
    }

    func stopRecordingAudio() -> URL? {
        agoraKit?.stopAudioRecording()

        DispatchQueue.main.async {
            self.isRecordingAudio = false
        }

        return recordingURL
    }

    // MARK: - Data Stream Messaging

    private func createDataStream() {
        let config = AgoraDataStreamConfig()
        config.ordered = AgoraConfig.dataStreamOrdered
        config.syncWithAudio = false

        agoraKit?.createDataStream(&dataStreamId, config: config)
    }

    private func sendMessage(_ message: GameMessage) {
        guard dataStreamId != 0 else { return }

        do {
            let data = try JSONEncoder().encode(message)
            agoraKit?.sendStreamMessage(dataStreamId, data: data)
        } catch {
            print("Failed to encode message: \(error)")
        }
    }

    private func sendStateSync() {
        guard let roomState = roomState else { return }

        // Convert UInt keys to String keys for JSON compatibility
        var votesStr: [String: UInt] = [:]
        var scoresStr: [String: Int] = [:]
        for (key, value) in roomState.votes { votesStr[String(key)] = value }
        for (key, value) in roomState.playerScores { scoresStr[String(key)] = value }

        let sync = GameMessage.StateSync(
            hostUserId: roomState.hostUserId,
            players: roomState.players,
            gamePhase: roomState.gamePhase,
            secretWord: roomState.secretWord,
            imposterUserId: roomState.imposterUserId,
            votes: votesStr,
            roundNumber: roomState.roundNumber,
            playerScores: scoresStr
        )

        sendMessage(.stateSync(sync))
    }

    private func handleMessage(_ message: GameMessage, from uid: UInt) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }

            switch message {
            case .playerJoined(let userId, let name, var slotIndex, var faceColorHex):
                // Check if placeholder player already exists (from RTC user-joined)
                if let existingIndex = self.roomState?.players.firstIndex(where: { $0.id == userId }) {
                    // Update placeholder with real name from data stream message
                    print("[Agora] Updating placeholder player with real name: \(name)")
                    self.roomState?.players[existingIndex].name = name
                    if !faceColorHex.isEmpty {
                        self.roomState?.players[existingIndex].faceColorHex = faceColorHex
                    }

                    // If host, broadcast the update to others
                    if self.roomState?.isHost == true {
                        self.sendStateSync()
                    }
                } else {
                    // No placeholder exists - add the player normally
                    // In quick match, assign proper slot based on what's available
                    if self.isQuickMatching {
                        if let availableSlot = self.roomState?.nextAvailableSlot() {
                            slotIndex = availableSlot
                            faceColorHex = multiplayerFaceColors[availableSlot % multiplayerFaceColors.count]
                        }
                    }

                    let player = RemotePlayer(
                        id: userId,
                        slotIndex: slotIndex,
                        name: name,
                        isConnected: true,
                        faceColorHex: faceColorHex
                    )
                    self.roomState?.addPlayer(player)

                    // If host, send state sync to new player
                    if self.roomState?.isHost == true {
                        self.sendStateSync()
                    }
                }

                // Check auto-start for quick match
                if self.isQuickMatching {
                    self.checkAutoStartQuickMatch()
                }

            case .playerLeft(let userId):
                self.roomState?.removePlayer(userId: userId)

            case .gameStarted(let secretWord, let imposterUserId):
                self.roomState?.secretWord = secretWord
                self.roomState?.imposterUserId = imposterUserId
                self.roomState?.gamePhase = .playing

            case .stateSync(let sync):
                // Apply full state from host
                self.roomState?.hostUserId = sync.hostUserId
                self.roomState?.players = sync.players
                self.roomState?.gamePhase = sync.gamePhase
                self.roomState?.secretWord = sync.secretWord
                self.roomState?.imposterUserId = sync.imposterUserId

                // Apply voting fields (convert string keys back to UInt)
                if let votesStr = sync.votes {
                    var votes: [UInt: UInt] = [:]
                    for (key, value) in votesStr {
                        if let keyUInt = UInt(key) {
                            votes[keyUInt] = value
                        }
                    }
                    self.roomState?.votes = votes
                }
                if let roundNumber = sync.roundNumber {
                    self.roomState?.roundNumber = roundNumber
                }
                if let scoresStr = sync.playerScores {
                    var scores: [UInt: Int] = [:]
                    for (key, value) in scoresStr {
                        if let keyUInt = UInt(key) {
                            scores[keyUInt] = value
                        }
                    }
                    self.roomState?.playerScores = scores
                }

            case .requestSync:
                // Only host responds to sync requests
                if self.roomState?.isHost == true {
                    self.sendStateSync()
                }

            case .vote(let voterId, let targetId):
                // Record the vote
                self.roomState?.addVote(voterId: voterId, targetId: targetId)

                // If host and all votes are in, automatically end the round
                if let roomState = self.roomState, roomState.isHost && roomState.allPlayersVoted() {
                    self.endRound()
                }

            case .roundResults(let imposterUserId, _, _, let totalScores):
                // Convert string keys back to UInt
                var scores: [UInt: Int] = [:]
                for (key, value) in totalScores {
                    if let keyUInt = UInt(key) {
                        scores[keyUInt] = value
                    }
                }

                self.roomState?.playerScores = scores
                self.roomState?.gamePhase = .results
                // Ensure we have the correct imposter stored
                self.roomState?.imposterUserId = imposterUserId

            case .nextRound(let secretWord, let imposterUserId, let roundNumber):
                self.roomState?.secretWord = secretWord
                self.roomState?.imposterUserId = imposterUserId
                self.roomState?.gamePhase = .playing
                self.roomState?.votes = [:]
                self.roomState?.roundNumber = roundNumber
            }
        }
    }
}

// MARK: - AgoraRtcEngineDelegate

extension AgoraManager: AgoraRtcEngineDelegate {

    func rtcEngine(_ engine: AgoraRtcEngineKit, didJoinChannel channel: String, withUid uid: UInt, elapsed: Int) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }

            // Track our own UID
            self.allConnectedUIDs.insert(uid)

            // Handle quick match differently
            if self.isQuickMatching {
                self.handleQuickMatchJoin(uid: uid)
                return
            }

            // Extract room code from channel name
            let roomCode = channel.replacingOccurrences(of: AgoraConfig.channelPrefix, with: "")

            if self.isHosting {
                // Create room state as host
                self.roomState = RoomState(roomCode: roomCode, hostUserId: uid)
                self.roomState?.localUserId = uid

                // Add self as first player
                let player = RemotePlayer(
                    id: uid,
                    slotIndex: 0,
                    name: self.localPlayerName,
                    isConnected: true,
                    faceColorHex: self.localFaceColorHex
                )
                self.roomState?.addPlayer(player)
            } else {
                // Joining existing room - create temporary state, will be updated by host sync
                self.roomState = RoomState(roomCode: roomCode, hostUserId: 0)  // Host ID will come from sync
                self.roomState?.localUserId = uid
            }

            self.isConnected = true
            self.connectionError = nil

            // Create data stream for game messages
            self.createDataStream()

            // Apply random voice effect so everyone sounds different
            self.applyRandomVoiceEffect()

            // If not host, request sync and announce join
            if !self.isHosting {
                self.sendMessage(.requestSync)

                // Joiner takes slot 1+ (host always has slot 0)
                // We'll use slots 1, 2, 3 for joiners
                let slot = 1  // Will be adjusted if needed when more players join
                let colorHex = multiplayerFaceColors[slot % multiplayerFaceColors.count]
                self.localFaceColorHex = colorHex

                // Add ourselves to local player list immediately
                let localPlayer = RemotePlayer(
                    id: uid,
                    slotIndex: slot,
                    name: self.localPlayerName,
                    isConnected: true,
                    faceColorHex: colorHex
                )
                self.roomState?.addPlayer(localPlayer)

                let message = GameMessage.playerJoined(
                    userId: uid,
                    name: self.localPlayerName,
                    slotIndex: slot,
                    faceColorHex: colorHex
                )
                self.sendMessage(message)
            }
        }
    }

    /// Handle joining quick match channel
    private func handleQuickMatchJoin(uid: UInt) {
        // Create room state with "QUICK" as room code
        self.roomState = RoomState(roomCode: "QUICK", hostUserId: uid)  // Initially assume we're host (lowest UID)
        self.roomState?.localUserId = uid

        // Assign slot 0 initially (will be recalculated when others join)
        let slot = 0
        let colorHex = multiplayerFaceColors[slot]
        self.localFaceColorHex = colorHex

        // Add self as first player
        let player = RemotePlayer(
            id: uid,
            slotIndex: slot,
            name: self.localPlayerName,
            isConnected: true,
            faceColorHex: colorHex
        )
        self.roomState?.addPlayer(player)

        self.isConnected = true
        self.connectionError = nil

        // Create data stream for game messages
        self.createDataStream()

        // Apply random voice effect so everyone sounds different
        self.applyRandomVoiceEffect()

        // Announce our presence
        let message = GameMessage.playerJoined(
            userId: uid,
            name: self.localPlayerName,
            slotIndex: slot,
            faceColorHex: colorHex
        )
        self.sendMessage(message)
    }

    func rtcEngine(_ engine: AgoraRtcEngineKit, didOccurError errorCode: AgoraErrorCode) {
        DispatchQueue.main.async { [weak self] in
            self?.connectionError = "Connection error: \(errorCode.rawValue)"
            self?.isConnected = false
        }
    }

    func rtcEngine(_ engine: AgoraRtcEngineKit, didJoinedOfUid uid: UInt, elapsed: Int) {
        // Remote user joined
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.playerAmplitudes[uid] = 0

            // Track this UID for quick match
            if self.isQuickMatching {
                self.allConnectedUIDs.insert(uid)
                self.recalculateQuickMatchHost()
            }

            // Add placeholder player immediately (name will be updated via data stream)
            // This ensures cross-platform players appear even before data stream sync
            if let roomState = self.roomState {
                let existingPlayer = roomState.players.first { $0.id == uid }
                if existingPlayer == nil, let slot = roomState.nextAvailableSlot() {
                    let colorHex = multiplayerFaceColors[slot % multiplayerFaceColors.count]
                    let player = RemotePlayer(
                        id: uid,
                        slotIndex: slot,
                        name: "Player \(slot + 1)",  // Placeholder name until data stream sync
                        isConnected: true,
                        faceColorHex: colorHex
                    )
                    print("[Agora] Adding placeholder player: \(player)")
                    self.roomState?.addPlayer(player)

                    // If we're the host, send state sync to everyone
                    if roomState.isHost {
                        self.sendStateSync()
                    }
                }
            }

            // Check auto-start AFTER adding the player
            if self.isQuickMatching {
                self.checkAutoStartQuickMatch()
            }
        }
    }

    func rtcEngine(_ engine: AgoraRtcEngineKit, didOfflineOfUid uid: UInt, reason: AgoraUserOfflineReason) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.roomState?.removePlayer(userId: uid)
            self.playerAmplitudes.removeValue(forKey: uid)

            // Track UID removal for quick match
            if self.isQuickMatching {
                self.allConnectedUIDs.remove(uid)
                self.recalculateQuickMatchHost()
            }

            // Broadcast player left
            self.sendMessage(.playerLeft(userId: uid))
        }
    }

    func rtcEngine(_ engine: AgoraRtcEngineKit, reportAudioVolumeIndicationOfSpeakers speakers: [AgoraRtcAudioVolumeInfo], totalVolume: Int) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }

            // Reset all amplitudes
            var newAmplitudes: [UInt: CGFloat] = [:]

            for speaker in speakers {
                // speaker.uid is 0 for local user
                let uid = speaker.uid == 0 ? (self.roomState?.localUserId ?? 0) : speaker.uid

                // Convert volume (0-255) to amplitude (0-1)
                let amplitude = CGFloat(speaker.volume) / 255.0
                newAmplitudes[uid] = amplitude
            }

            // Apply smoothing to existing amplitudes
            for (uid, _) in self.playerAmplitudes {
                if newAmplitudes[uid] == nil {
                    // Decay amplitude for silent players
                    let current = self.playerAmplitudes[uid] ?? 0
                    newAmplitudes[uid] = current * 0.7
                }
            }

            self.playerAmplitudes = newAmplitudes
        }
    }

    func rtcEngine(_ engine: AgoraRtcEngineKit, receiveStreamMessageFromUid uid: UInt, streamId: Int, data: Data) {
        print("[Agora] Received data stream from UID \(uid), size: \(data.count) bytes")
        if let jsonString = String(data: data, encoding: .utf8) {
            print("[Agora] Raw JSON: \(jsonString)")
        }
        do {
            let message = try JSONDecoder().decode(GameMessage.self, from: data)
            print("[Agora] Decoded message successfully: \(message)")
            handleMessage(message, from: uid)
        } catch {
            print("[Agora] Failed to decode message: \(error)")
        }
    }

    func rtcEngine(_ engine: AgoraRtcEngineKit, didOccurStreamMessageErrorFromUid uid: UInt, streamId: Int, error: Int, missed: Int, cached: Int) {
        print("Stream message error from \(uid): \(error)")
    }
}

// MARK: - Amplitude Helpers

extension AgoraManager {
    /// Get amplitude for a specific player slot
    func amplitude(forSlot slot: Int) -> CGFloat {
        guard let player = roomState?.players.first(where: { $0.slotIndex == slot }) else {
            return 0
        }
        return playerAmplitudes[player.id] ?? 0
    }

    /// Get amplitude for a specific user ID
    func amplitude(forUserId userId: UInt) -> CGFloat {
        return playerAmplitudes[userId] ?? 0
    }

    /// Check if a player is currently speaking
    func isSpeaking(slot: Int) -> Bool {
        return amplitude(forSlot: slot) > 0.05
    }
}

// MARK: - Quick Match Helpers

extension AgoraManager {
    /// Recalculate who is the auto-host (lowest UID) in quick match
    func recalculateQuickMatchHost() {
        guard isQuickMatching, let roomState = roomState else { return }

        // Find the lowest UID among all connected players
        guard let lowestUID = allConnectedUIDs.min() else { return }

        // Update host if changed
        if roomState.hostUserId != lowestUID {
            self.roomState?.hostUserId = lowestUID

            // If we became host, send state sync
            if lowestUID == roomState.localUserId {
                sendStateSync()
            }
        }
    }

    /// Check if we have 4 players and should auto-start the game
    func checkAutoStartQuickMatch() {
        guard isQuickMatching,
              let roomState = roomState,
              roomState.gamePhase == .lobby,
              roomState.players.count >= 4,
              roomState.isHost else { return }

        // Cancel any existing timer
        autoStartTimer?.invalidate()

        // Wait 2 seconds then start game (allows late joiners to sync)
        autoStartTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: false) { [weak self] _ in
            DispatchQueue.main.async {
                guard let self = self,
                      self.isQuickMatching,
                      let state = self.roomState,
                      state.gamePhase == .lobby,
                      state.players.count >= 4,
                      state.isHost else { return }

                self.startGame()
            }
        }
    }
}

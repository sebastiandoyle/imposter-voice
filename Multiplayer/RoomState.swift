import SwiftUI

/// Represents a remote player in the multiplayer room
struct RemotePlayer: Identifiable, Codable, Equatable {
    let id: UInt              // Agora user ID
    let slotIndex: Int        // 0-3 position in grid
    var name: String
    var isConnected: Bool

    // Face customization
    var faceColorHex: String

    var faceColor: Color {
        Color(hex: faceColorHex)
    }

    static func == (lhs: RemotePlayer, rhs: RemotePlayer) -> Bool {
        lhs.id == rhs.id &&
        lhs.slotIndex == rhs.slotIndex &&
        lhs.name == rhs.name &&
        lhs.isConnected == rhs.isConnected &&
        lhs.faceColorHex == rhs.faceColorHex
    }
}

/// The phase of the multiplayer game
enum GamePhase: String, Codable {
    case lobby      // Waiting for players to join
    case playing    // Game in progress (voting happens during this phase)
    case results    // Showing who the imposter is and scores
}

/// The complete state of a multiplayer room
class RoomState: ObservableObject {
    @Published var roomCode: String
    @Published var hostUserId: UInt
    @Published var localUserId: UInt = 0
    @Published var players: [RemotePlayer] = []
    @Published var gamePhase: GamePhase = .lobby
    @Published var secretWord: String?
    @Published var imposterUserId: UInt?
    // Voting & scoring
    @Published var votes: [UInt: UInt] = [:]           // voterId → targetId
    @Published var roundNumber: Int = 1
    @Published var playerScores: [UInt: Int] = [:]     // playerId → total score

    var isHost: Bool {
        localUserId == hostUserId
    }

    var localPlayer: RemotePlayer? {
        players.first { $0.id == localUserId }
    }

    var localSlotIndex: Int? {
        localPlayer?.slotIndex
    }

    var localWord: String? {
        guard let localId = localPlayer?.id else { return nil }
        if localId == imposterUserId {
            return "IMPOSTER"
        }
        return secretWord
    }

    var isLocalImposter: Bool {
        localUserId == imposterUserId
    }

    init(roomCode: String, hostUserId: UInt) {
        self.roomCode = roomCode
        self.hostUserId = hostUserId
    }

    func addPlayer(_ player: RemotePlayer) {
        if !players.contains(where: { $0.id == player.id }) {
            players.append(player)
            players.sort { $0.slotIndex < $1.slotIndex }
        }
    }

    func removePlayer(userId: UInt) {
        players.removeAll { $0.id == userId }
    }

    func updatePlayerConnection(userId: UInt, isConnected: Bool) {
        if let index = players.firstIndex(where: { $0.id == userId }) {
            players[index].isConnected = isConnected
        }
    }

    func nextAvailableSlot() -> Int? {
        let usedSlots = Set(players.map { $0.slotIndex })
        for slot in 0..<AgoraConfig.maxPlayersPerRoom {
            if !usedSlots.contains(slot) {
                return slot
            }
        }
        return nil
    }

    // MARK: - Voting helpers

    func addVote(voterId: UInt, targetId: UInt) {
        votes[voterId] = targetId
    }

    func hasVoted(_ userId: UInt) -> Bool {
        votes[userId] != nil
    }

    func allPlayersVoted() -> Bool {
        players.allSatisfy { votes[$0.id] != nil }
    }

    var voteCount: Int {
        votes.count
    }

    func resetForNextRound() {
        votes = [:]
        roundNumber += 1
        gamePhase = .playing
    }
}

/// Messages sent between players via Agora data stream
enum GameMessage: Codable {
    case playerJoined(userId: UInt, name: String, slotIndex: Int, faceColorHex: String)
    case playerLeft(userId: UInt)
    case gameStarted(secretWord: String, imposterUserId: UInt)
    case stateSync(StateSync)
    case requestSync  // New player asks host for current state
    // Voting messages
    case vote(voterId: UInt, targetId: UInt)
    case roundResults(imposterUserId: UInt, imposterCaught: Bool, scores: [String: Int], totalScores: [String: Int])
    case nextRound(secretWord: String, imposterUserId: UInt, roundNumber: Int)

    struct StateSync: Codable {
        let hostUserId: UInt
        let players: [RemotePlayer]
        let gamePhase: GamePhase
        let secretWord: String?
        let imposterUserId: UInt?
        // Voting & scoring
        let votes: [String: UInt]?           // JSON requires string keys
        let roundNumber: Int?
        let playerScores: [String: Int]?
    }

    // Custom coding to handle enum with associated values
    private enum CodingKeys: String, CodingKey {
        case type, userId, name, slotIndex, faceColorHex, secretWord, imposterUserId, stateSync
        case voterId, targetId, imposterCaught, scores, totalScores, roundNumber
    }

    private enum MessageType: String, Codable {
        case playerJoined, playerLeft, gameStarted, stateSync, requestSync
        case vote, roundResults, nextRound
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let type = try container.decode(MessageType.self, forKey: .type)

        switch type {
        case .playerJoined:
            let userId = try container.decode(UInt.self, forKey: .userId)
            let name = try container.decode(String.self, forKey: .name)
            let slotIndex = try container.decode(Int.self, forKey: .slotIndex)
            let faceColorHex = try container.decode(String.self, forKey: .faceColorHex)
            self = .playerJoined(userId: userId, name: name, slotIndex: slotIndex, faceColorHex: faceColorHex)
        case .playerLeft:
            let userId = try container.decode(UInt.self, forKey: .userId)
            self = .playerLeft(userId: userId)
        case .gameStarted:
            let secretWord = try container.decode(String.self, forKey: .secretWord)
            let imposterUserId = try container.decode(UInt.self, forKey: .imposterUserId)
            self = .gameStarted(secretWord: secretWord, imposterUserId: imposterUserId)
        case .stateSync:
            let sync = try container.decode(StateSync.self, forKey: .stateSync)
            self = .stateSync(sync)
        case .requestSync:
            self = .requestSync
        case .vote:
            let voterId = try container.decode(UInt.self, forKey: .voterId)
            let targetId = try container.decode(UInt.self, forKey: .targetId)
            self = .vote(voterId: voterId, targetId: targetId)
        case .roundResults:
            let imposterUserId = try container.decode(UInt.self, forKey: .imposterUserId)
            let imposterCaught = try container.decode(Bool.self, forKey: .imposterCaught)
            let scores = try container.decode([String: Int].self, forKey: .scores)
            let totalScores = try container.decode([String: Int].self, forKey: .totalScores)
            self = .roundResults(imposterUserId: imposterUserId, imposterCaught: imposterCaught, scores: scores, totalScores: totalScores)
        case .nextRound:
            let secretWord = try container.decode(String.self, forKey: .secretWord)
            let imposterUserId = try container.decode(UInt.self, forKey: .imposterUserId)
            let roundNumber = try container.decode(Int.self, forKey: .roundNumber)
            self = .nextRound(secretWord: secretWord, imposterUserId: imposterUserId, roundNumber: roundNumber)
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)

        switch self {
        case .playerJoined(let userId, let name, let slotIndex, let faceColorHex):
            try container.encode(MessageType.playerJoined, forKey: .type)
            try container.encode(userId, forKey: .userId)
            try container.encode(name, forKey: .name)
            try container.encode(slotIndex, forKey: .slotIndex)
            try container.encode(faceColorHex, forKey: .faceColorHex)
        case .playerLeft(let userId):
            try container.encode(MessageType.playerLeft, forKey: .type)
            try container.encode(userId, forKey: .userId)
        case .gameStarted(let secretWord, let imposterUserId):
            try container.encode(MessageType.gameStarted, forKey: .type)
            try container.encode(secretWord, forKey: .secretWord)
            try container.encode(imposterUserId, forKey: .imposterUserId)
        case .stateSync(let sync):
            try container.encode(MessageType.stateSync, forKey: .type)
            try container.encode(sync, forKey: .stateSync)
        case .requestSync:
            try container.encode(MessageType.requestSync, forKey: .type)
        case .vote(let voterId, let targetId):
            try container.encode(MessageType.vote, forKey: .type)
            try container.encode(voterId, forKey: .voterId)
            try container.encode(targetId, forKey: .targetId)
        case .roundResults(let imposterUserId, let imposterCaught, let scores, let totalScores):
            try container.encode(MessageType.roundResults, forKey: .type)
            try container.encode(imposterUserId, forKey: .imposterUserId)
            try container.encode(imposterCaught, forKey: .imposterCaught)
            try container.encode(scores, forKey: .scores)
            try container.encode(totalScores, forKey: .totalScores)
        case .nextRound(let secretWord, let imposterUserId, let roundNumber):
            try container.encode(MessageType.nextRound, forKey: .type)
            try container.encode(secretWord, forKey: .secretWord)
            try container.encode(imposterUserId, forKey: .imposterUserId)
            try container.encode(roundNumber, forKey: .roundNumber)
        }
    }
}

// Default player names for multiplayer
let multiplayerPlayerNames = ["Alex", "Jordan", "Sam", "Riley"]

// Available face colors
let multiplayerFaceColors: [String] = [
    "F97316",  // Orange
    "22C55E",  // Green
    "3B82F6",  // Blue
    "EC4899"   // Pink
]

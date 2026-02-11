import Foundation

/// Configuration constants for Agora SDK
/// IMPORTANT: Replace with your actual App ID from console.agora.io
enum AgoraConfig {
    // Free tier includes 10,000 minutes/month
    static let appId = "b4bd44cb2f7f46ad918fbe53914e3c55"

    // Channel configuration
    static let channelPrefix = "imposter_"  // Prefix for room channels
    static let maxPlayersPerRoom = 4

    // Quick match channel (shared by all players looking for random match)
    static let quickMatchChannel = "imposter_quickmatch"

    // Audio settings
    static let enableAudioVolumeIndication = true
    static let volumeIndicationInterval = 100  // ms between volume updates
    static let volumeIndicationSmooth = 3      // Smoothing factor (1-10)

    // Data stream settings
    static let dataStreamReliable = true
    static let dataStreamOrdered = true
}

/// Helper to generate a 4-digit room code
func generateRoomCode() -> String {
    let digits = (0..<4).map { _ in String(Int.random(in: 0...9)) }
    return digits.joined()
}

/// Convert room code to Agora channel name
func channelName(for roomCode: String) -> String {
    return "\(AgoraConfig.channelPrefix)\(roomCode)"
}

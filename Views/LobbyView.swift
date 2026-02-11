import SwiftUI

struct LobbyView: View {
    @EnvironmentObject var agoraManager: AgoraManager
    @Environment(\.dismiss) var dismiss

    let isHost: Bool
    let playerName: String
    var roomCode: String?  // Only provided when joining

    @State private var navigateToGame = false
    @State private var createdRoomCode: String?

    // Design colors
    private let backgroundColor = Color(hex: "0F0F23")
    private let primaryColor = Color(hex: "6366F1")
    private let accentGreen = Color(hex: "22C55E")
    private let cardBG = Color(hex: "1E1E3F")

    var displayRoomCode: String {
        createdRoomCode ?? roomCode ?? "----"
    }

    var body: some View {
        ZStack {
            backgroundColor.ignoresSafeArea()

            VStack(spacing: 24) {
                // Header
                Text(isHost ? "YOUR ROOM" : "JOINING ROOM")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .tracking(2)
                    .padding(.top, 20)

                // Room code display
                VStack(spacing: 8) {
                    Text("Room Code")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.white.opacity(0.6))

                    HStack(spacing: 12) {
                        ForEach(Array(displayRoomCode), id: \.self) { char in
                            Text(String(char))
                                .font(.system(size: 48, weight: .black, design: .monospaced))
                                .foregroundColor(.white)
                                .frame(width: 60, height: 72)
                                .background(
                                    RoundedRectangle(cornerRadius: 12)
                                        .fill(cardBG)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 12)
                                                .stroke(primaryColor.opacity(0.5), lineWidth: 2)
                                        )
                                )
                        }
                    }

                    if isHost {
                        Text("Share this code with friends!")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(primaryColor)
                            .padding(.top, 4)
                    }
                }
                .padding(.vertical, 20)

                // Player slots
                VStack(spacing: 12) {
                    Text("PLAYERS (\(agoraManager.roomState?.players.count ?? 0)/4)")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.6))
                        .tracking(1)

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        ForEach(0..<4, id: \.self) { slot in
                            PlayerSlotView(
                                slot: slot,
                                player: agoraManager.roomState?.players.first { $0.slotIndex == slot },
                                isLocal: agoraManager.roomState?.players.first { $0.slotIndex == slot }?.id == agoraManager.roomState?.localUserId
                            )
                        }
                    }
                }
                .padding(.horizontal, 20)

                Spacer()

                // Connection status
                if let error = agoraManager.connectionError {
                    Text(error)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(Color(hex: "EF4444"))
                        .padding()
                } else if !agoraManager.isConnected {
                    HStack(spacing: 8) {
                        ProgressView()
                            .tint(.white)
                        Text("Connecting...")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(.white.opacity(0.6))
                    }
                }

                // Action buttons
                VStack(spacing: 12) {
                    if isHost && agoraManager.isConnected {
                        Button(action: startGame) {
                            HStack {
                                Image(systemName: "play.fill")
                                Text("START GAME")
                            }
                            .font(.system(size: 18, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(
                                RoundedRectangle(cornerRadius: 16)
                                    .fill(accentGreen)
                            )
                        }
                        .disabled((agoraManager.roomState?.players.count ?? 0) < 2)
                        .opacity((agoraManager.roomState?.players.count ?? 0) < 2 ? 0.5 : 1)
                    }

                    Button(action: leaveRoom) {
                        Text("LEAVE ROOM")
                            .font(.system(size: 16, weight: .semibold, design: .rounded))
                            .foregroundColor(.white.opacity(0.7))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(Color.white.opacity(0.2), lineWidth: 1)
                            )
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 30)
            }
        }
        .navigationBarBackButtonHidden(true)
        .navigationDestination(isPresented: $navigateToGame) {
            MultiplayerGameView()
                .environmentObject(agoraManager)
        }
        .onAppear {
            if isHost {
                createdRoomCode = agoraManager.createRoom(playerName: playerName)
            } else if let code = roomCode {
                agoraManager.joinRoom(code: code, playerName: playerName)
            }
        }
        .onChange(of: agoraManager.roomState?.gamePhase) { newPhase in
            if newPhase == .playing {
                navigateToGame = true
            }
        }
        .onChange(of: agoraManager.isConnected) { isConnected in
            // Dismiss if disconnected from room
            if !isConnected {
                dismiss()
            }
        }
    }

    private func startGame() {
        agoraManager.startGame()
    }

    private func leaveRoom() {
        agoraManager.leaveRoom()
        dismiss()
    }
}

// MARK: - Player Slot View

struct PlayerSlotView: View {
    let slot: Int
    let player: RemotePlayer?
    let isLocal: Bool

    private let cardBG = Color(hex: "1E1E3F")
    private let accentGreen = Color(hex: "22C55E")

    var body: some View {
        VStack(spacing: 8) {
            if let player = player {
                // Filled slot
                AnimatedFace(
                    faceColor: player.faceColor,
                    expressionState: ExpressionState.forType(.neutral),
                    isSpeaking: false
                )
                .scaleEffect(0.7)

                HStack(spacing: 4) {
                    Text(player.name)
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundColor(.white)

                    if isLocal {
                        Text("YOU")
                            .font(.system(size: 8, weight: .black))
                            .foregroundColor(.white)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(accentGreen))
                    }
                }

                Circle()
                    .fill(player.isConnected ? Color(hex: "22C55E") : Color(hex: "EF4444"))
                    .frame(width: 8, height: 8)
            } else {
                // Empty slot
                Circle()
                    .stroke(Color.white.opacity(0.2), style: StrokeStyle(lineWidth: 2, dash: [8, 4]))
                    .frame(width: 70, height: 70)

                Text("Waiting...")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.white.opacity(0.3))

                Circle()
                    .fill(Color.white.opacity(0.1))
                    .frame(width: 8, height: 8)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(cardBG)
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(
                            isLocal ? accentGreen.opacity(0.5) : Color.white.opacity(0.1),
                            lineWidth: isLocal ? 2 : 1
                        )
                )
        )
    }
}

#Preview {
    LobbyView(isHost: true, playerName: "Alex")
        .environmentObject(AgoraManager())
}

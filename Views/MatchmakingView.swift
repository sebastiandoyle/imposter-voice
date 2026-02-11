import SwiftUI

struct MatchmakingView: View {
    @EnvironmentObject var agoraManager: AgoraManager
    @Environment(\.dismiss) var dismiss

    let playerName: String
    @State private var navigateToGame = false
    @State private var searchingDots = ""
    @State private var dotTimer: Timer?
    @State private var rotationAngle: Double = 0

    // Design colors
    private let backgroundColor = Color(hex: "0F0F23")
    private let primaryColor = Color(hex: "6366F1")
    private let accentPink = Color(hex: "EC4899")
    private let cardBG = Color(hex: "1E1E3F")

    var playerCount: Int {
        agoraManager.roomState?.players.count ?? 0
    }

    var body: some View {
        ZStack {
            backgroundColor.ignoresSafeArea()

            VStack(spacing: 32) {
                Spacer()

                // Title
                VStack(spacing: 8) {
                    Text("QUICK PLAY")
                        .font(.system(size: 32, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                        .tracking(2)

                    Text("Random Matchmaking")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(accentPink)
                }

                // Searching animation
                VStack(spacing: 16) {
                    // Animated searching indicator
                    TimelineView(.animation) { timeline in
                        let seconds = timeline.date.timeIntervalSinceReferenceDate
                        ZStack {
                            Circle()
                                .stroke(accentPink.opacity(0.2), lineWidth: 4)
                                .frame(width: 100, height: 100)

                            Circle()
                                .trim(from: 0, to: 0.25)
                                .stroke(accentPink, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                                .frame(width: 100, height: 100)
                                .rotationEffect(.degrees(seconds * 60))

                            Image(systemName: "person.3.fill")
                                .font(.system(size: 36))
                                .foregroundColor(accentPink)
                        }
                    }

                    Text("Finding players\(searchingDots)")
                        .font(.system(size: 18, weight: .semibold, design: .rounded))
                        .foregroundColor(.white)
                        .frame(width: 200)

                    Text("\(playerCount)/4")
                        .font(.system(size: 48, weight: .black, design: .rounded))
                        .foregroundColor(accentPink)
                }

                // Player slots grid
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    ForEach(0..<4, id: \.self) { slot in
                        MatchmakingSlotView(
                            slot: slot,
                            player: agoraManager.roomState?.players.first { $0.slotIndex == slot },
                            isLocal: agoraManager.roomState?.players.first { $0.slotIndex == slot }?.id == agoraManager.roomState?.localUserId
                        )
                    }
                }
                .padding(.horizontal, 24)

                Spacer()

                // Cancel button
                Button(action: cancelMatchmaking) {
                    Text("CANCEL")
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundColor(.white.opacity(0.7))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(Color.white.opacity(0.2), lineWidth: 1)
                        )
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
            agoraManager.joinQuickMatch(playerName: playerName)
            startDotAnimation()
        }
        .onDisappear {
            dotTimer?.invalidate()
        }
        .onChange(of: agoraManager.roomState?.gamePhase) { phase in
            if phase == .playing {
                navigateToGame = true
            }
        }
        .onChange(of: agoraManager.isConnected) { isConnected in
            if !isConnected && !navigateToGame {
                dismiss()
            }
        }
    }

    private func startDotAnimation() {
        dotTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
            withAnimation {
                if searchingDots.count >= 3 {
                    searchingDots = ""
                } else {
                    searchingDots += "."
                }
            }
        }
    }

    private func cancelMatchmaking() {
        agoraManager.leaveRoom()
        dismiss()
    }
}

// MARK: - Matchmaking Slot View

struct MatchmakingSlotView: View {
    let slot: Int
    let player: RemotePlayer?
    let isLocal: Bool

    private let cardBG = Color(hex: "1E1E3F")
    private let accentPink = Color(hex: "EC4899")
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
                .scaleEffect(0.6)

                HStack(spacing: 4) {
                    Text(player.name)
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .lineLimit(1)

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
                    .fill(accentGreen)
                    .frame(width: 8, height: 8)
            } else {
                // Empty slot - waiting animation
                ZStack {
                    Circle()
                        .stroke(Color.white.opacity(0.1), style: StrokeStyle(lineWidth: 2, dash: [8, 4]))
                        .frame(width: 60, height: 60)

                    Text("?")
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.2))
                }

                Text("Waiting...")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.white.opacity(0.3))

                Circle()
                    .fill(Color.white.opacity(0.1))
                    .frame(width: 8, height: 8)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity)
        .frame(height: 130)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(cardBG)
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(
                            isLocal ? accentGreen.opacity(0.5) : (player != nil ? accentPink.opacity(0.3) : Color.white.opacity(0.1)),
                            lineWidth: isLocal ? 2 : 1
                        )
                )
        )
    }
}

#Preview {
    MatchmakingView(playerName: "Alex")
        .environmentObject(AgoraManager())
}

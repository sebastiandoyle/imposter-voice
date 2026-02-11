import SwiftUI

struct MainMenuView: View {
    @EnvironmentObject var agoraManager: AgoraManager
    @State private var showSoloGame = false
    @State private var showQuickPlay = false
    @State private var showCreateRoom = false
    @State private var showJoinRoom = false
    @State private var playerName = ""

    // Design colors
    private let backgroundColor = Color(hex: "0F0F23")
    private let primaryColor = Color(hex: "6366F1")
    private let accentPink = Color(hex: "EC4899")
    private let accentOrange = Color(hex: "F97316")
    private let accentGreen = Color(hex: "22C55E")

    var body: some View {
        NavigationStack {
            ZStack {
                backgroundColor.ignoresSafeArea()

                VStack(spacing: 24) {
                    Spacer()
                        .frame(maxHeight: 40)

                    // Title
                    VStack(spacing: 8) {
                        Text("IMPOSTER")
                            .font(.system(size: 44, weight: .black, design: .rounded))
                            .foregroundColor(.white)
                            .tracking(4)

                        Text("VOICE CALL")
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .foregroundColor(primaryColor)
                            .tracking(2)
                    }

                    // Animated faces preview
                    HStack(spacing: 12) {
                        ForEach(0..<4) { index in
                            AnimatedFace(
                                faceColor: Color(hex: multiplayerFaceColors[index]),
                                expressionState: ExpressionState.forType(.neutral),
                                isSpeaking: false
                            )
                            .scaleEffect(0.7)
                        }
                    }
                    .padding(.vertical, 12)

                    Spacer()
                        .frame(maxHeight: 20)

                    // Player name input
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Your Name")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(.white.opacity(0.6))

                        TextField("Enter your name", text: $playerName)
                            .textFieldStyle(CustomTextFieldStyle())
                            .autocapitalization(.words)
                            .disableAutocorrection(true)
                    }
                    .padding(.horizontal, 40)

                    // Menu buttons
                    VStack(spacing: 12) {
                        // Solo Play button
                        Button(action: { showSoloGame = true }) {
                            MenuButton(
                                title: "PLAY SOLO",
                                subtitle: "Practice mode",
                                icon: "person.fill",
                                color: primaryColor
                            )
                        }
                        .disabled(playerName.isEmpty)

                        // Quick Play button - random matchmaking
                        Button(action: { showQuickPlay = true }) {
                            MenuButton(
                                title: "QUICK PLAY",
                                subtitle: "Random players",
                                icon: "person.3.fill",
                                color: accentPink
                            )
                        }
                        .disabled(playerName.isEmpty)

                        // Create Room button
                        Button(action: { showCreateRoom = true }) {
                            MenuButton(
                                title: "CREATE ROOM",
                                subtitle: "Host a game",
                                icon: "plus.circle.fill",
                                color: accentGreen
                            )
                        }
                        .disabled(playerName.isEmpty)

                        // Join Room button
                        Button(action: { showJoinRoom = true }) {
                            MenuButton(
                                title: "JOIN ROOM",
                                subtitle: "Enter code",
                                icon: "arrow.right.circle.fill",
                                color: accentOrange
                            )
                        }
                        .disabled(playerName.isEmpty)
                    }
                    .padding(.horizontal, 24)

                    Spacer()
                        .frame(maxHeight: 30)

                    // Footer
                    Text("Speak to animate your character!")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.white.opacity(0.4))
                        .padding(.bottom, 20)
                }
            }
            .navigationDestination(isPresented: $showSoloGame) {
                ContentView()
            }
            .navigationDestination(isPresented: $showQuickPlay) {
                MatchmakingView(playerName: playerName)
                    .environmentObject(agoraManager)
            }
            .navigationDestination(isPresented: $showCreateRoom) {
                LobbyView(isHost: true, playerName: playerName)
                    .environmentObject(agoraManager)
            }
            .navigationDestination(isPresented: $showJoinRoom) {
                JoinRoomView(playerName: playerName)
                    .environmentObject(agoraManager)
            }
        }
        .onAppear {
            // Set default name if empty
            if playerName.isEmpty {
                playerName = multiplayerPlayerNames.randomElement() ?? "Player"
            }
        }
    }
}

// MARK: - Menu Button Component

struct MenuButton: View {
    let title: String
    let subtitle: String
    let icon: String
    let color: Color

    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .font(.system(size: 24, weight: .bold))
                .foregroundColor(.white)
                .frame(width: 50, height: 50)
                .background(
                    Circle()
                        .fill(color)
                )

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundColor(.white)

                Text(subtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.white.opacity(0.5))
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.white.opacity(0.3))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color.white.opacity(0.05))
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(color.opacity(0.3), lineWidth: 1)
                )
        )
    }
}

// MARK: - Custom Text Field Style

struct CustomTextFieldStyle: TextFieldStyle {
    func _body(configuration: TextField<Self._Label>) -> some View {
        configuration
            .padding(16)
            .font(.system(size: 16, weight: .medium))
            .foregroundColor(.white)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.white.opacity(0.05))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.white.opacity(0.1), lineWidth: 1)
                    )
            )
    }
}

#Preview {
    MainMenuView()
        .environmentObject(AgoraManager())
}

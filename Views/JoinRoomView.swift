import SwiftUI

struct JoinRoomView: View {
    @EnvironmentObject var agoraManager: AgoraManager
    @Environment(\.dismiss) var dismiss

    let playerName: String
    @State private var roomCode = ""
    @State private var navigateToLobby = false

    // Design colors
    private let backgroundColor = Color(hex: "0F0F23")
    private let primaryColor = Color(hex: "6366F1")
    private let accentOrange = Color(hex: "F97316")
    private let cardBG = Color(hex: "1E1E3F")

    var body: some View {
        ZStack {
            backgroundColor.ignoresSafeArea()

            VStack(spacing: 32) {
                // Header
                VStack(spacing: 8) {
                    Text("JOIN ROOM")
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .tracking(2)

                    Text("Enter the 4-digit code")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.white.opacity(0.6))
                }
                .padding(.top, 40)

                Spacer()

                // Code display
                HStack(spacing: 12) {
                    ForEach(0..<4, id: \.self) { index in
                        CodeDigitView(
                            digit: digit(at: index),
                            isFilled: index < roomCode.count,
                            isActive: index == roomCode.count
                        )
                    }
                }

                // Number pad
                VStack(spacing: 12) {
                    ForEach(0..<3) { row in
                        HStack(spacing: 12) {
                            ForEach(1..<4) { col in
                                let number = row * 3 + col
                                NumberButton(number: number) {
                                    addDigit(String(number))
                                }
                            }
                        }
                    }

                    HStack(spacing: 12) {
                        // Empty space
                        Color.clear
                            .frame(width: 80, height: 60)

                        NumberButton(number: 0) {
                            addDigit("0")
                        }

                        // Delete button
                        Button(action: deleteDigit) {
                            Image(systemName: "delete.left.fill")
                                .font(.system(size: 24, weight: .semibold))
                                .foregroundColor(.white)
                                .frame(width: 80, height: 60)
                                .background(
                                    RoundedRectangle(cornerRadius: 12)
                                        .fill(Color.white.opacity(0.1))
                                )
                        }
                    }
                }
                .padding(.horizontal, 40)

                Spacer()

                // Join button
                Button(action: joinRoom) {
                    HStack {
                        Image(systemName: "arrow.right.circle.fill")
                        Text("JOIN")
                    }
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(
                        RoundedRectangle(cornerRadius: 16)
                            .fill(roomCode.count == 4 ? accentOrange : Color.white.opacity(0.1))
                    )
                }
                .disabled(roomCode.count != 4)
                .padding(.horizontal, 24)

                // Back button
                Button(action: { dismiss() }) {
                    Text("BACK")
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundColor(.white.opacity(0.7))
                }
                .padding(.bottom, 30)
            }
        }
        .navigationBarBackButtonHidden(true)
        .navigationDestination(isPresented: $navigateToLobby) {
            LobbyView(isHost: false, playerName: playerName, roomCode: roomCode)
                .environmentObject(agoraManager)
        }
    }

    private func digit(at index: Int) -> String {
        guard index < roomCode.count else { return "" }
        let charIndex = roomCode.index(roomCode.startIndex, offsetBy: index)
        return String(roomCode[charIndex])
    }

    private func addDigit(_ digit: String) {
        guard roomCode.count < 4 else { return }
        roomCode += digit

        // Auto-join when 4 digits entered
        if roomCode.count == 4 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                joinRoom()
            }
        }
    }

    private func deleteDigit() {
        guard !roomCode.isEmpty else { return }
        roomCode.removeLast()
    }

    private func joinRoom() {
        guard roomCode.count == 4 else { return }
        navigateToLobby = true
    }
}

// MARK: - Code Digit View

struct CodeDigitView: View {
    let digit: String
    let isFilled: Bool
    let isActive: Bool

    private let cardBG = Color(hex: "1E1E3F")
    private let primaryColor = Color(hex: "6366F1")

    var body: some View {
        Text(digit.isEmpty ? " " : digit)
            .font(.system(size: 48, weight: .black, design: .monospaced))
            .foregroundColor(.white)
            .frame(width: 60, height: 72)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(cardBG)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(
                                isActive ? primaryColor : (isFilled ? primaryColor.opacity(0.5) : Color.white.opacity(0.1)),
                                lineWidth: isActive ? 2 : 1
                            )
                    )
            )
            .scaleEffect(isActive ? 1.05 : 1.0)
            .animation(.spring(response: 0.2), value: isActive)
    }
}

// MARK: - Number Button

struct NumberButton: View {
    let number: Int
    let action: () -> Void

    private let cardBG = Color(hex: "1E1E3F")

    var body: some View {
        Button(action: action) {
            Text("\(number)")
                .font(.system(size: 32, weight: .bold, design: .rounded))
                .foregroundColor(.white)
                .frame(width: 80, height: 60)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(cardBG)
                )
        }
    }
}

#Preview {
    JoinRoomView(playerName: "Alex")
        .environmentObject(AgoraManager())
}

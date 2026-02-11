import SwiftUI

struct PlayerCard: View {
    let name: String
    let faceColor: Color
    let isSpeaking: Bool
    let expressionState: ExpressionState
    let word: String
    let isImposter: Bool
    let isSelected: Bool
    var showWord: Bool = true  // New parameter - defaults to true for backwards compatibility

    // Design colors
    private let primaryColor = Color(hex: "6366F1")
    private let cardBG = Color(hex: "1E1E3F")
    private let imposterRed = Color(hex: "EF4444")
    private let selectedGreen = Color(hex: "22C55E")

    var body: some View {
        VStack(spacing: 8) {
            // Word label above face - only show if showWord is true
            if showWord {
                Text(word)
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .foregroundColor(isImposter ? imposterRed : .white)
                    .tracking(1)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4)
                    .background(
                        Capsule()
                            .fill(isImposter ? imposterRed.opacity(0.2) : Color.white.opacity(0.1))
                    )
                    .overlay(
                        Capsule()
                            .stroke(isImposter ? imposterRed.opacity(0.5) : Color.white.opacity(0.2), lineWidth: 1)
                    )
            } else {
                // Placeholder to maintain layout
                Text("???")
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .foregroundColor(.white.opacity(0.3))
                    .tracking(1)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4)
                    .background(
                        Capsule()
                            .fill(Color.white.opacity(0.05))
                    )
                    .overlay(
                        Capsule()
                            .stroke(Color.white.opacity(0.1), lineWidth: 1)
                    )
            }

            // Animated face with expression state
            AnimatedFace(
                faceColor: faceColor,
                expressionState: expressionState,
                isSpeaking: isSpeaking
            )

            // Player name with YOU badge if selected
            HStack(spacing: 6) {
                Text(name)
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundColor(.white)

                if isSelected {
                    Text("YOU")
                        .font(.system(size: 10, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            Capsule()
                                .fill(selectedGreen)
                        )
                }
            }

            // Speaking indicator
            if isSpeaking {
                Text("Speaking")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(primaryColor)
                    .transition(.opacity)
            } else {
                Text(" ")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.clear)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(cardBG)
                .overlay(
                    RoundedRectangle(cornerRadius: 20)
                        .stroke(
                            isSelected
                                ? selectedGreen
                                : (isSpeaking ? primaryColor.opacity(0.5) : Color.white.opacity(0.1)),
                            lineWidth: isSelected ? 2 : 1
                        )
                )
        )
        .shadow(
            color: isSelected
                ? selectedGreen.opacity(0.3)
                : (isSpeaking ? primaryColor.opacity(0.4) : .clear),
            radius: 15,
            x: 0,
            y: 8
        )
        .animation(.easeInOut(duration: 0.3), value: isSpeaking)
        .animation(.easeInOut(duration: 0.2), value: isSelected)
    }
}

#Preview {
    ZStack {
        Color(hex: "0F0F23").ignoresSafeArea()
        VStack {
            HStack {
                PlayerCard(
                    name: "Alex",
                    faceColor: Color(hex: "F97316"),
                    isSpeaking: true,
                    expressionState: ExpressionState.forType(.intense, intensity: 0.7),
                    word: "BANANA",
                    isImposter: false,
                    isSelected: true,
                    showWord: true
                )
                PlayerCard(
                    name: "Jordan",
                    faceColor: Color(hex: "22C55E"),
                    isSpeaking: false,
                    expressionState: ExpressionState.forType(.suspicious),
                    word: "IMPOSTER",
                    isImposter: true,
                    isSelected: false,
                    showWord: false
                )
            }
        }
        .padding()
    }
}

import SwiftUI

struct AnimatedFace: View {
    let faceColor: Color
    let expressionState: ExpressionState
    let isSpeaking: Bool
    var size: CGFloat = 100

    // Design colors
    private let primaryColor = Color(hex: "6366F1")

    // Scale factor based on size (relative to default 100)
    private var scaleFactor: CGFloat { size / 100.0 }

    var body: some View {
        faceContent
            .scaleEffect(scaleFactor)
            .frame(width: size, height: size)
    }

    @ViewBuilder
    private var faceContent: some View {
        ZStack {
            // Face background circle
            Circle()
                .fill(faceColor)
                .frame(width: 100, height: 100)

            // Left eyebrow - uses independent angle
            RoundedRectangle(cornerRadius: 2)
                .fill(Color.black.opacity(0.8))
                .frame(width: 22, height: 5)
                .rotationEffect(.degrees(-expressionState.leftEyebrowAngle), anchor: .trailing)
                .offset(x: -18, y: -22 + expressionState.eyebrowOffset)

            // Right eyebrow - uses independent angle (can be different for asymmetric expressions)
            RoundedRectangle(cornerRadius: 2)
                .fill(Color.black.opacity(0.8))
                .frame(width: 22, height: 5)
                .rotationEffect(.degrees(expressionState.rightEyebrowAngle), anchor: .leading)
                .offset(x: 18, y: -22 + expressionState.eyebrowOffset)

            // Left eye
            Ellipse()
                .fill(Color.white)
                .frame(width: 18, height: 22 * expressionState.eyeSquint)
                .overlay(
                    Circle()
                        .fill(Color.black)
                        .frame(width: 10, height: 10)
                        .offset(y: 2)
                )
                .offset(x: -18, y: -2)

            // Right eye
            Ellipse()
                .fill(Color.white)
                .frame(width: 18, height: 22 * expressionState.eyeSquint)
                .overlay(
                    Circle()
                        .fill(Color.black)
                        .frame(width: 10, height: 10)
                        .offset(y: 2)
                )
                .offset(x: 18, y: -2)

            // Mouth
            MouthShape(openAmount: expressionState.mouthOpen)
                .fill(Color.black.opacity(0.85))
                .frame(width: 35, height: expressionState.mouthOpen + 5)
                .offset(y: 28)

            // Teeth visible when mouth is open enough
            if expressionState.mouthOpen > 12 {
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color.white)
                    .frame(width: 25, height: 6)
                    .offset(y: 22)
            }

            // Glowing ring when speaking
            if isSpeaking {
                Circle()
                    .stroke(
                        LinearGradient(
                            colors: [primaryColor, primaryColor.opacity(0.6)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 4
                    )
                    .frame(width: 108, height: 108)
                    .shadow(color: primaryColor.opacity(0.6), radius: 10)
            }
        }
        .animation(.spring(response: 0.08, dampingFraction: 0.7), value: expressionState.mouthOpen)
        .animation(.spring(response: 0.08, dampingFraction: 0.7), value: expressionState.eyeSquint)
        .animation(.spring(response: 0.12, dampingFraction: 0.7), value: expressionState.leftEyebrowAngle)
        .animation(.spring(response: 0.12, dampingFraction: 0.7), value: expressionState.rightEyebrowAngle)
        .animation(.spring(response: 0.08, dampingFraction: 0.7), value: isSpeaking)
    }
}

// Custom mouth shape that opens from center
struct MouthShape: Shape {
    var openAmount: CGFloat

    var animatableData: CGFloat {
        get { openAmount }
        set { openAmount = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()

        if openAmount < 8 {
            // Closed/slightly open - horizontal oval
            path.addEllipse(in: rect)
        } else {
            // Open mouth - rounded rectangle
            path.addRoundedRect(in: rect, cornerSize: CGSize(width: rect.width/3, height: rect.height/3))
        }

        return path
    }
}

// Color extension for hex colors
extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}

#Preview {
    ZStack {
        Color(hex: "0F0F23").ignoresSafeArea()
        VStack(spacing: 20) {
            HStack(spacing: 20) {
                AnimatedFace(
                    faceColor: Color(hex: "F97316"),
                    expressionState: ExpressionState.forType(.neutral),
                    isSpeaking: false
                )
                AnimatedFace(
                    faceColor: Color(hex: "22C55E"),
                    expressionState: ExpressionState.forType(.intense, intensity: 0.5),
                    isSpeaking: true
                )
                AnimatedFace(
                    faceColor: Color(hex: "3B82F6"),
                    expressionState: ExpressionState.forType(.suspicious),
                    isSpeaking: false
                )
            }
            HStack(spacing: 20) {
                AnimatedFace(
                    faceColor: Color(hex: "EC4899"),
                    expressionState: ExpressionState.forType(.excited, intensity: 0.7),
                    isSpeaking: true
                )
                AnimatedFace(
                    faceColor: Color(hex: "8B5CF6"),
                    expressionState: ExpressionState.forType(.curious),
                    isSpeaking: false
                )
                AnimatedFace(
                    faceColor: Color(hex: "EAB308"),
                    expressionState: ExpressionState.forType(.thoughtful),
                    isSpeaking: false
                )
            }
        }
    }
}

import SwiftUI

struct RecordButton: View {
    let isRecording: Bool
    let duration: TimeInterval
    let action: () -> Void

    // Colors
    private let recordRed = Color(hex: "EF4444")
    private let backgroundColor = Color(hex: "1E1E3F")

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                // Recording indicator / Record icon
                ZStack {
                    if isRecording {
                        // Pulsing red circle
                        Circle()
                            .fill(recordRed)
                            .frame(width: 20, height: 20)
                            .modifier(PulseAnimation())
                    } else {
                        // Static red circle
                        Circle()
                            .fill(recordRed)
                            .frame(width: 20, height: 20)
                    }
                }

                // Text label
                if isRecording {
                    // Duration timer and STOP
                    HStack(spacing: 8) {
                        Text(formatDuration(duration))
                            .font(.system(size: 16, weight: .bold, design: .monospaced))
                            .foregroundColor(.white)

                        Text("STOP")
                            .font(.system(size: 14, weight: .heavy, design: .rounded))
                            .foregroundColor(.white)
                            .tracking(1)
                    }
                } else {
                    Text("RECORD")
                        .font(.system(size: 14, weight: .heavy, design: .rounded))
                        .foregroundColor(.white)
                        .tracking(1)
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 14)
            .background(
                Capsule()
                    .fill(isRecording ? recordRed.opacity(0.3) : backgroundColor)
                    .overlay(
                        Capsule()
                            .stroke(isRecording ? recordRed : Color.white.opacity(0.2), lineWidth: 2)
                    )
            )
            .shadow(color: isRecording ? recordRed.opacity(0.5) : .clear, radius: 10)
        }
        .buttonStyle(ScaleButtonStyle())
    }

    private func formatDuration(_ duration: TimeInterval) -> String {
        let minutes = Int(duration) / 60
        let seconds = Int(duration) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
}

// Pulse animation for recording indicator
struct PulseAnimation: ViewModifier {
    @State private var isPulsing = false

    func body(content: Content) -> some View {
        content
            .overlay(
                Circle()
                    .stroke(Color(hex: "EF4444").opacity(0.6), lineWidth: 3)
                    .scaleEffect(isPulsing ? 1.8 : 1.0)
                    .opacity(isPulsing ? 0 : 1)
                    .animation(
                        .easeOut(duration: 1.0)
                        .repeatForever(autoreverses: false),
                        value: isPulsing
                    )
            )
            .onAppear {
                isPulsing = true
            }
    }
}

// Scale button style for press feedback
struct ScaleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
            .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
    }
}

#Preview {
    ZStack {
        Color(hex: "0F0F23").ignoresSafeArea()
        VStack(spacing: 30) {
            RecordButton(isRecording: false, duration: 0) {}
            RecordButton(isRecording: true, duration: 5.5) {}
            RecordButton(isRecording: true, duration: 65) {}
        }
    }
}

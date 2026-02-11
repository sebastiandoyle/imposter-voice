import SwiftUI
import UIKit

// MARK: - Main Overlay

struct GameStartOverlay: View {
    let isImposter: Bool
    let secretWord: String
    let wordReady: Bool  // Whether the word data has been received
    let onComplete: () -> Void

    @State private var phase: AnimationPhase = .rules
    @State private var waitingForWord = false
    @State private var rulesStartTime: Date?

    enum AnimationPhase {
        case rules
        case suspense
        case reveal
        case complete
    }

    // Design colors
    private let backgroundColor = Color(hex: "0F0F23")
    private let primaryColor = Color(hex: "6366F1")
    private let imposterRed = Color(hex: "EF4444")
    private let successGreen = Color(hex: "22C55E")

    var body: some View {
        ZStack {
            // Dark backdrop
            Color.black.opacity(0.95)
                .ignoresSafeArea()

            // Content based on phase
            switch phase {
            case .rules:
                RulesView()
                    .transition(.opacity.combined(with: .scale(scale: 0.9)))
            case .suspense:
                SuspenseView()
                    .transition(.opacity.combined(with: .scale(scale: 0.9)))
            case .reveal:
                RevealView(isImposter: isImposter, word: secretWord)
                    .transition(.opacity.combined(with: .scale(scale: 0.8)))
            case .complete:
                EmptyView()
            }
        }
        .onAppear {
            rulesStartTime = Date()
            startAnimationSequence()
        }
        .onChange(of: wordReady) { ready in
            // If we're waiting for the word and it just arrived, proceed to reveal
            if ready && waitingForWord {
                waitingForWord = false
                proceedToReveal()
            }
        }
    }

    private func startAnimationSequence() {
        // Preload sounds
        SoundEffectManager.shared.preload()

        // Phase 1: Rules (2 seconds)
        // Already showing rules

        // Phase 2: Suspense (after 2.5s)
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
            withAnimation(.easeInOut(duration: 0.4)) {
                phase = .suspense
            }
            // Play suspense tone
            SoundEffectManager.shared.play(.suspense)
        }

        // Phase 3: Attempt reveal (after 4s)
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.0) {
            if wordReady {
                proceedToReveal()
            } else {
                // Word not ready yet, wait for it
                waitingForWord = true
            }
        }
    }

    private func proceedToReveal() {
        withAnimation(.spring(response: 0.6, dampingFraction: 0.7)) {
            phase = .reveal
        }

        // Trigger haptic
        let generator = UIImpactFeedbackGenerator(style: .heavy)
        generator.impactOccurred()

        // Play reveal sound
        if isImposter {
            SoundEffectManager.shared.play(.imposterReveal)
        } else {
            SoundEffectManager.shared.play(.wordReveal)
        }

        // Phase 4: Complete (2 seconds after reveal)
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            withAnimation(.easeOut(duration: 0.5)) {
                phase = .complete
            }
            onComplete()
        }
    }
}

// MARK: - Rules View

struct RulesView: View {
    @State private var showTitle = false
    @State private var showRule1 = false
    @State private var showRule2 = false
    @State private var showRule3 = false

    private let primaryColor = Color(hex: "6366F1")

    var body: some View {
        VStack(spacing: 32) {
            // Title
            Text("THE GAME BEGINS")
                .font(.system(size: 32, weight: .black, design: .rounded))
                .foregroundColor(.white)
                .tracking(3)
                .scaleEffect(showTitle ? 1.0 : 0.5)
                .opacity(showTitle ? 1 : 0)

            VStack(alignment: .leading, spacing: 20) {
                // Rule 1
                RuleRow(
                    icon: "person.3.fill",
                    text: "Everyone gets the same secret word...",
                    color: primaryColor
                )
                .offset(x: showRule1 ? 0 : -50)
                .opacity(showRule1 ? 1 : 0)

                // Rule 2
                RuleRow(
                    icon: "eye.slash.fill",
                    text: "...except ONE person - the IMPOSTER",
                    color: Color(hex: "EF4444")
                )
                .offset(x: showRule2 ? 0 : -50)
                .opacity(showRule2 ? 1 : 0)

                // Rule 3
                RuleRow(
                    icon: "bubble.left.and.bubble.right.fill",
                    text: "Talk and find out who doesn't know!",
                    color: Color(hex: "22C55E")
                )
                .offset(x: showRule3 ? 0 : -50)
                .opacity(showRule3 ? 1 : 0)
            }
            .padding(.horizontal, 24)
        }
        .onAppear {
            // Staggered animations
            withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) {
                showTitle = true
            }

            withAnimation(.spring(response: 0.5, dampingFraction: 0.7).delay(0.4)) {
                showRule1 = true
            }

            withAnimation(.spring(response: 0.5, dampingFraction: 0.7).delay(0.8)) {
                showRule2 = true
            }

            withAnimation(.spring(response: 0.5, dampingFraction: 0.7).delay(1.2)) {
                showRule3 = true
            }
        }
    }
}

struct RuleRow: View {
    let icon: String
    let text: String
    let color: Color

    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .font(.system(size: 24))
                .foregroundColor(color)
                .frame(width: 40)

            Text(text)
                .font(.system(size: 18, weight: .medium, design: .rounded))
                .foregroundColor(.white.opacity(0.9))
        }
    }
}

// MARK: - Suspense View

struct SuspenseView: View {
    @State private var pulseScale: CGFloat = 1.0
    @State private var rotation: Double = 0
    @State private var textOpacity: Double = 0.5

    private let primaryColor = Color(hex: "6366F1")

    var body: some View {
        VStack(spacing: 40) {
            // Pulsing question mark
            ZStack {
                // Glow behind
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [primaryColor.opacity(0.4), primaryColor.opacity(0)],
                            center: .center,
                            startRadius: 20,
                            endRadius: 100
                        )
                    )
                    .frame(width: 200, height: 200)
                    .scaleEffect(pulseScale)

                // Question mark
                Text("?")
                    .font(.system(size: 120, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                    .rotationEffect(.degrees(rotation))
                    .scaleEffect(pulseScale)
            }

            // Assigning roles text with shimmer
            Text("Assigning roles...")
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundColor(.white.opacity(textOpacity))
                .tracking(2)
        }
        .onAppear {
            // Pulsing animation
            withAnimation(.easeInOut(duration: 0.5).repeatForever(autoreverses: true)) {
                pulseScale = 1.15
            }

            // Subtle rotation wobble
            withAnimation(.easeInOut(duration: 0.3).repeatForever(autoreverses: true)) {
                rotation = 5
            }

            // Text opacity pulse
            withAnimation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true)) {
                textOpacity = 1.0
            }
        }
    }
}

// MARK: - Reveal View

struct RevealView: View {
    let isImposter: Bool
    let word: String

    @State private var showContent = false
    @State private var showParticles = false
    @State private var shake = false

    private let imposterRed = Color(hex: "EF4444")
    private let successGreen = Color(hex: "22C55E")

    var body: some View {
        ZStack {
            // Particle effects
            if showParticles {
                ParticleView(color: isImposter ? imposterRed : successGreen)
            }

            VStack(spacing: 24) {
                if isImposter {
                    // Imposter reveal
                    imposterReveal
                } else {
                    // Normal player reveal
                    normalReveal
                }
            }
            .scaleEffect(showContent ? 1.0 : 0.3)
            .opacity(showContent ? 1 : 0)
            .modifier(ShakeEffect(shakes: shake && isImposter ? 4 : 0))
        }
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.6)) {
                showContent = true
            }

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                showParticles = true

                if isImposter {
                    // Add shake for imposter
                    withAnimation(.default) {
                        shake = true
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var imposterReveal: some View {
        VStack(spacing: 20) {
            // Icon
            ZStack {
                // Red glow
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [imposterRed.opacity(0.6), imposterRed.opacity(0)],
                            center: .center,
                            startRadius: 30,
                            endRadius: 120
                        )
                    )
                    .frame(width: 240, height: 240)

                Image(systemName: "theatermasks.fill")
                    .font(.system(size: 80))
                    .foregroundColor(imposterRed)
            }

            Text("YOU ARE THE")
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundColor(.white.opacity(0.7))
                .tracking(4)

            Text("IMPOSTER")
                .font(.system(size: 42, weight: .black, design: .rounded))
                .foregroundColor(imposterRed)
                .tracking(2)
                .shadow(color: imposterRed.opacity(0.5), radius: 20)

            Text("Blend in and don't get caught!")
                .font(.system(size: 16, weight: .medium, design: .rounded))
                .foregroundColor(.white.opacity(0.6))
                .padding(.top, 8)
        }
    }

    @ViewBuilder
    private var normalReveal: some View {
        VStack(spacing: 20) {
            // Icon
            ZStack {
                // Green glow
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [successGreen.opacity(0.4), successGreen.opacity(0)],
                            center: .center,
                            startRadius: 30,
                            endRadius: 120
                        )
                    )
                    .frame(width: 240, height: 240)

                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 80))
                    .foregroundColor(successGreen)
            }

            Text("YOUR WORD IS")
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundColor(.white.opacity(0.7))
                .tracking(4)

            Text(word.uppercased())
                .font(.system(size: 42, weight: .black, design: .rounded))
                .foregroundColor(.white)
                .padding(.horizontal, 32)
                .padding(.vertical, 12)
                .background(
                    Capsule()
                        .fill(successGreen.opacity(0.2))
                        .overlay(
                            Capsule()
                                .stroke(successGreen.opacity(0.5), lineWidth: 2)
                        )
                )

            Text("Find the imposter!")
                .font(.system(size: 16, weight: .medium, design: .rounded))
                .foregroundColor(.white.opacity(0.6))
                .padding(.top, 8)
        }
    }
}

// MARK: - Particle View

struct ParticleView: View {
    let color: Color

    @State private var particles: [Particle] = []
    @State private var viewSize: CGSize = .zero

    struct Particle: Identifiable {
        let id = UUID()
        var x: CGFloat
        var y: CGFloat
        var scale: CGFloat
        var opacity: Double
        var rotation: Double
    }

    var body: some View {
        GeometryReader { geometry in
            TimelineView(.animation) { timeline in
                Canvas { context, size in
                    for particle in particles {
                        let rect = CGRect(
                            x: particle.x - 4 * particle.scale,
                            y: particle.y - 4 * particle.scale,
                            width: 8 * particle.scale,
                            height: 8 * particle.scale
                        )

                        context.opacity = particle.opacity
                        context.fill(
                            Circle().path(in: rect),
                            with: .color(color)
                        )
                    }
                }
            }
            .onAppear {
                viewSize = geometry.size
                createParticles()
            }
        }
    }

    private func createParticles() {
        let centerX = viewSize.width / 2
        let centerY = viewSize.height / 2

        // Create initial burst of particles
        for _ in 0..<50 {
            let particle = Particle(
                x: centerX + CGFloat.random(in: -20...20),
                y: centerY + CGFloat.random(in: -20...20),
                scale: CGFloat.random(in: 0.5...2.0),
                opacity: 1.0,
                rotation: Double.random(in: 0...360)
            )
            particles.append(particle)
        }

        // Animate particles outward
        withAnimation(.easeOut(duration: 1.5)) {
            for i in particles.indices {
                let angle = Double.random(in: 0...(2 * .pi))
                let distance = CGFloat.random(in: 100...300)
                particles[i].x += cos(angle) * distance
                particles[i].y += sin(angle) * distance
                particles[i].opacity = 0
                particles[i].scale *= 0.3
            }
        }
    }
}

// MARK: - Shake Effect

struct ShakeEffect: GeometryEffect {
    var shakes: Int
    var animatableData: CGFloat {
        get { CGFloat(shakes) }
        set { shakes = Int(newValue) }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        let translation = sin(CGFloat(shakes) * .pi * 2) * 10
        return ProjectionTransform(CGAffineTransform(translationX: translation, y: 0))
    }
}

// MARK: - Preview

#Preview("Normal Player") {
    GameStartOverlay(
        isImposter: false,
        secretWord: "Banana",
        wordReady: true,
        onComplete: {}
    )
}

#Preview("Imposter") {
    GameStartOverlay(
        isImposter: true,
        secretWord: "???",
        wordReady: true,
        onComplete: {}
    )
}

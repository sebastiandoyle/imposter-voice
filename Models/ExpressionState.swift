import SwiftUI

// Expression types for animated faces
enum ExpressionType: String, CaseIterable, Codable {
    case neutral
    case excited
    case intense
    case surprised
    case suspicious
    case curious
    case content
    case thoughtful
}

// Shared expression state that both SwiftUI views and CoreGraphics renderers can use
struct ExpressionState: Codable {
    var leftEyebrowAngle: CGFloat = 0      // -30 to 30 degrees
    var rightEyebrowAngle: CGFloat = 0     // -30 to 30 degrees (independent for asymmetric)
    var eyebrowOffset: CGFloat = 0         // vertical offset
    var eyeSquint: CGFloat = 1.0           // 1.0 = normal, 0.5 = squinted
    var mouthOpen: CGFloat = 5             // 5 = closed, 30 = wide open
    var expressionType: ExpressionType = .neutral

    // Factory method to create expression state for a given type and intensity
    static func forType(_ type: ExpressionType, intensity: CGFloat = 0) -> ExpressionState {
        switch type {
        case .neutral:
            return ExpressionState()

        case .excited:
            return ExpressionState(
                leftEyebrowAngle: 15,
                rightEyebrowAngle: 15,
                eyebrowOffset: -4,
                eyeSquint: 1.0,
                mouthOpen: 5 + intensity * 20,
                expressionType: .excited
            )

        case .intense:
            return ExpressionState(
                leftEyebrowAngle: -25 * intensity,
                rightEyebrowAngle: -25 * intensity,
                eyebrowOffset: 6 * intensity,
                eyeSquint: 1.0 - intensity * 0.5,
                mouthOpen: 5 + intensity * 25,
                expressionType: .intense
            )

        case .surprised:
            return ExpressionState(
                leftEyebrowAngle: 20,
                rightEyebrowAngle: 5,
                eyebrowOffset: -6,
                eyeSquint: 1.1,
                mouthOpen: 15 + intensity * 10,
                expressionType: .surprised
            )

        case .suspicious:
            return ExpressionState(
                leftEyebrowAngle: 15,
                rightEyebrowAngle: -10,
                eyebrowOffset: 0,
                eyeSquint: 0.85,
                mouthOpen: 5,
                expressionType: .suspicious
            )

        case .curious:
            return ExpressionState(
                leftEyebrowAngle: 10,
                rightEyebrowAngle: 10,
                eyebrowOffset: -3,
                eyeSquint: 1.0,
                mouthOpen: 5,
                expressionType: .curious
            )

        case .content:
            return ExpressionState(
                leftEyebrowAngle: 5,
                rightEyebrowAngle: 5,
                eyebrowOffset: 0,
                eyeSquint: 0.95,
                mouthOpen: 5,
                expressionType: .content
            )

        case .thoughtful:
            return ExpressionState(
                leftEyebrowAngle: -8,
                rightEyebrowAngle: -8,
                eyebrowOffset: 2,
                eyeSquint: 0.9,
                mouthOpen: 5,
                expressionType: .thoughtful
            )
        }
    }

    // Interpolate between two states for smooth transitions
    static func lerp(_ a: ExpressionState, _ b: ExpressionState, t: CGFloat) -> ExpressionState {
        return ExpressionState(
            leftEyebrowAngle: a.leftEyebrowAngle + (b.leftEyebrowAngle - a.leftEyebrowAngle) * t,
            rightEyebrowAngle: a.rightEyebrowAngle + (b.rightEyebrowAngle - a.rightEyebrowAngle) * t,
            eyebrowOffset: a.eyebrowOffset + (b.eyebrowOffset - a.eyebrowOffset) * t,
            eyeSquint: a.eyeSquint + (b.eyeSquint - a.eyeSquint) * t,
            mouthOpen: a.mouthOpen + (b.mouthOpen - a.mouthOpen) * t,
            expressionType: t < 0.5 ? a.expressionType : b.expressionType
        )
    }
}

// Manages expression state over time, handling talking expressions, linger, and idle cycling
class ExpressionManager: ObservableObject {
    @Published var currentState = ExpressionState()

    private var lastTalkingTime: Date?
    private var lingerDuration: TimeInterval = 0
    private var idleTimer: Timer?
    private var currentIdleState = ExpressionState()
    private var targetIdleState = ExpressionState()
    private var idleTransitionProgress: CGFloat = 1.0
    private var lastTalkingExpression: ExpressionType = .neutral

    private let idleExpressions: [ExpressionType] = [.neutral, .curious, .suspicious, .content, .thoughtful]
    private let talkingExpressions: [(threshold: CGFloat, types: [ExpressionType])] = [
        (0.7, [.intense, .excited]),
        (0.4, [.surprised, .excited]),
        (0.0, [.neutral])
    ]

    // Update expression based on amplitude and speaking state
    func update(amplitude: CGFloat, isSpeaking: Bool) {
        if isSpeaking && amplitude > 0.05 {
            // Talking - pick expression based on amplitude
            let type = talkingExpression(for: amplitude)
            currentState = ExpressionState.forType(type, intensity: amplitude)
            lastTalkingTime = Date()
            lingerDuration = Double.random(in: 0...1)
            lastTalkingExpression = type
            stopIdleCycle()
        } else if let lastTalking = lastTalkingTime {
            // Check linger period
            if Date().timeIntervalSince(lastTalking) >= lingerDuration {
                lastTalkingTime = nil
                startIdleCycle()
            }
            // Keep current expression during linger (already set)
        } else {
            // Idle - interpolate between expressions
            updateIdleTransition()
        }
    }

    // Get expression state for a given amplitude (used for recording)
    func expressionState(for amplitude: CGFloat, isSpeaking: Bool) -> ExpressionState {
        if isSpeaking && amplitude > 0.05 {
            let type = talkingExpression(for: amplitude)
            return ExpressionState.forType(type, intensity: amplitude)
        }
        return currentState
    }

    private func talkingExpression(for amplitude: CGFloat) -> ExpressionType {
        // Occasionally vary the expression even at the same amplitude level
        // to make talking feel more dynamic
        for (threshold, types) in talkingExpressions {
            if amplitude > threshold {
                // 30% chance to pick a different expression than last time if same level
                if types.contains(lastTalkingExpression) && Bool.random() && types.count > 1 {
                    let otherTypes = types.filter { $0 != lastTalkingExpression }
                    return otherTypes.randomElement() ?? types[0]
                }
                return types.randomElement() ?? .neutral
            }
        }
        return .neutral
    }

    private func startIdleCycle() {
        guard idleTimer == nil else { return }
        pickNewIdleTarget()
        idleTimer = Timer.scheduledTimer(withTimeInterval: Double.random(in: 2...4), repeats: true) { [weak self] _ in
            self?.pickNewIdleTarget()
        }
    }

    private func stopIdleCycle() {
        idleTimer?.invalidate()
        idleTimer = nil
        idleTransitionProgress = 1.0
    }

    private func pickNewIdleTarget() {
        currentIdleState = targetIdleState
        let newType = idleExpressions.randomElement() ?? .neutral
        targetIdleState = ExpressionState.forType(newType)
        idleTransitionProgress = 0
    }

    private func updateIdleTransition() {
        idleTransitionProgress = min(1.0, idleTransitionProgress + 0.02) // ~0.5s transition at 30fps
        currentState = ExpressionState.lerp(currentIdleState, targetIdleState, t: idleTransitionProgress)
    }

    deinit {
        idleTimer?.invalidate()
    }
}

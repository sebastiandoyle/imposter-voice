import SwiftUI
import Combine

class VoiceSimulator: ObservableObject {
    @Published var activeSpeakerIndex: Int = 0
    @Published var currentAmplitude: CGFloat = 0.0

    private var speakingTimer: Timer?
    private var amplitudeTimer: Timer?
    private var speakingDuration: TimeInterval = 0
    private var targetSpeakingDuration: TimeInterval = 3.0

    let playerCount = 4

    init() {
        startSimulation()
    }

    deinit {
        stopSimulation()
    }

    func startSimulation() {
        // Timer for amplitude updates (30fps for smooth animation)
        amplitudeTimer = Timer.scheduledTimer(withTimeInterval: 1.0/30.0, repeats: true) { [weak self] _ in
            self?.updateAmplitude()
        }

        // Timer for switching speakers
        speakingTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            self?.updateSpeaker()
        }
    }

    func stopSimulation() {
        amplitudeTimer?.invalidate()
        speakingTimer?.invalidate()
        amplitudeTimer = nil
        speakingTimer = nil
    }

    private func updateAmplitude() {
        // Generate realistic voice amplitude with natural variation
        let baseAmplitude = CGFloat.random(in: 0.3...0.9)
        let noise = CGFloat.random(in: -0.2...0.2)

        // Occasionally add pauses (brief silence while speaking)
        let shouldPause = Int.random(in: 0...20) == 0

        if shouldPause {
            currentAmplitude = 0.1
        } else {
            currentAmplitude = max(0.1, min(1.0, baseAmplitude + noise))
        }
    }

    private func updateSpeaker() {
        speakingDuration += 0.1

        if speakingDuration >= targetSpeakingDuration {
            // Switch to next speaker
            speakingDuration = 0
            targetSpeakingDuration = TimeInterval.random(in: 2.0...4.0)

            // Move to next speaker (cycle through all 4)
            activeSpeakerIndex = (activeSpeakerIndex + 1) % playerCount
        }
    }
}

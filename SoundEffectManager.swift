import AVFoundation
import Accelerate

/// Manages sound effect playback using programmatically generated audio
class SoundEffectManager {
    static let shared = SoundEffectManager()

    enum Sound: String, CaseIterable {
        case whoosh = "whoosh"
        case suspense = "suspense"
        case imposterReveal = "imposter_reveal"
        case wordReveal = "word_reveal"
    }

    private var players: [Sound: AVAudioPlayer] = [:]
    private var isPreloaded = false

    private init() {}

    /// Preload all sounds into memory for instant playback
    func preload() {
        guard !isPreloaded else { return }

        for sound in Sound.allCases {
            if let data = generateSound(sound) {
                do {
                    let player = try AVAudioPlayer(data: data)
                    player.prepareToPlay()
                    players[sound] = player
                } catch {
                    print("Failed to create player for \(sound.rawValue): \(error)")
                }
            }
        }

        isPreloaded = true
    }

    /// Play a sound effect
    func play(_ sound: Sound) {
        // Ensure sounds are preloaded
        if !isPreloaded {
            preload()
        }

        // Create a new player instance for overlapping sounds
        if let data = generateSound(sound) {
            do {
                let player = try AVAudioPlayer(data: data)
                player.volume = volumeForSound(sound)
                player.play()
                // Store reference to prevent deallocation
                players[sound] = player
            } catch {
                print("Failed to play \(sound.rawValue): \(error)")
            }
        }
    }

    private func volumeForSound(_ sound: Sound) -> Float {
        switch sound {
        case .whoosh: return 0.5
        case .suspense: return 0.6
        case .imposterReveal: return 0.8
        case .wordReveal: return 0.7
        }
    }

    // MARK: - Sound Generation

    private func generateSound(_ sound: Sound) -> Data? {
        switch sound {
        case .whoosh:
            return generateWhoosh()
        case .suspense:
            return generateSuspense()
        case .imposterReveal:
            return generateImposterReveal()
        case .wordReveal:
            return generateWordReveal()
        }
    }

    /// Quick swoosh sound - frequency sweep from high to low
    private func generateWhoosh() -> Data? {
        let sampleRate: Double = 44100
        let duration: Double = 0.3
        let numSamples = Int(sampleRate * duration)

        var samples = [Float](repeating: 0, count: numSamples)

        for i in 0..<numSamples {
            let t = Double(i) / sampleRate
            let progress = t / duration

            // Frequency sweeps from 2000Hz to 200Hz
            let frequency = 2000.0 * pow(0.1, progress)

            // Amplitude envelope - quick attack, exponential decay
            let envelope = exp(-progress * 8) * (1 - exp(-progress * 50))

            // Add some noise for texture
            let noise = Float.random(in: -0.3...0.3) * Float(1 - progress)

            let sample = Float(sin(2.0 * .pi * frequency * t) * envelope) + noise * Float(envelope)
            samples[i] = sample * 0.5
        }

        return createWAVData(samples: samples, sampleRate: Int(sampleRate))
    }

    /// Low pulsing suspense tone
    private func generateSuspense() -> Data? {
        let sampleRate: Double = 44100
        let duration: Double = 1.5
        let numSamples = Int(sampleRate * duration)

        var samples = [Float](repeating: 0, count: numSamples)

        for i in 0..<numSamples {
            let t = Double(i) / sampleRate

            // Low frequency (80Hz base)
            let baseFreq = 80.0
            let modFreq = 3.0 // Pulsing at 3Hz

            // Amplitude modulation for pulsing effect
            let pulseEnvelope = 0.5 + 0.5 * sin(2.0 * .pi * modFreq * t)

            // Overall fade in/out envelope
            let fadeIn = min(1.0, t * 4)
            let fadeOut = min(1.0, (duration - t) * 2)
            let envelope = fadeIn * fadeOut * pulseEnvelope

            // Mix of low frequencies for richness
            let tone1 = sin(2.0 * .pi * baseFreq * t)
            let tone2 = sin(2.0 * .pi * baseFreq * 1.5 * t) * 0.5
            let tone3 = sin(2.0 * .pi * baseFreq * 2.0 * t) * 0.25

            samples[i] = Float((tone1 + tone2 + tone3) * envelope * 0.4)
        }

        return createWAVData(samples: samples, sampleRate: Int(sampleRate))
    }

    /// Dramatic low stinger for imposter reveal
    private func generateImposterReveal() -> Data? {
        let sampleRate: Double = 44100
        let duration: Double = 0.8
        let numSamples = Int(sampleRate * duration)

        var samples = [Float](repeating: 0, count: numSamples)

        for i in 0..<numSamples {
            let t = Double(i) / sampleRate
            let progress = t / duration

            // Sharp attack, slow decay envelope
            let attack = min(1.0, t * 20)
            let decay = exp(-progress * 3)
            let envelope = attack * decay

            // Low dramatic chord (minor-ish)
            let freq1 = 65.0  // C2
            let freq2 = 78.0  // D#2 (minor third)
            let freq3 = 98.0  // G2

            // Add slight pitch drop for drama
            let pitchDrop = 1.0 - progress * 0.1

            let tone1 = sin(2.0 * .pi * freq1 * pitchDrop * t)
            let tone2 = sin(2.0 * .pi * freq2 * pitchDrop * t) * 0.8
            let tone3 = sin(2.0 * .pi * freq3 * pitchDrop * t) * 0.6

            // Add some distortion/growl
            let combined = (tone1 + tone2 + tone3) * envelope
            let distorted = tanh(combined * 2) * 0.5

            samples[i] = Float(distorted)
        }

        return createWAVData(samples: samples, sampleRate: Int(sampleRate))
    }

    /// Positive chime/ding for word reveal
    private func generateWordReveal() -> Data? {
        let sampleRate: Double = 44100
        let duration: Double = 0.5
        let numSamples = Int(sampleRate * duration)

        var samples = [Float](repeating: 0, count: numSamples)

        for i in 0..<numSamples {
            let t = Double(i) / sampleRate
            let progress = t / duration

            // Bell-like envelope - sharp attack, long decay
            let attack = min(1.0, t * 100)
            let decay = exp(-progress * 6)
            let envelope = attack * decay

            // Major chord frequencies (C major-ish, higher register)
            let freq1 = 523.0  // C5
            let freq2 = 659.0  // E5
            let freq3 = 784.0  // G5
            let freq4 = 1047.0 // C6 (octave)

            // Bell tones with different decay rates
            let tone1 = sin(2.0 * .pi * freq1 * t) * exp(-progress * 4)
            let tone2 = sin(2.0 * .pi * freq2 * t) * exp(-progress * 5) * 0.7
            let tone3 = sin(2.0 * .pi * freq3 * t) * exp(-progress * 6) * 0.5
            let tone4 = sin(2.0 * .pi * freq4 * t) * exp(-progress * 8) * 0.3

            samples[i] = Float((tone1 + tone2 + tone3 + tone4) * envelope * 0.4)
        }

        return createWAVData(samples: samples, sampleRate: Int(sampleRate))
    }

    // MARK: - WAV File Creation

    private func createWAVData(samples: [Float], sampleRate: Int) -> Data? {
        let numChannels: Int16 = 1
        let bitsPerSample: Int16 = 16
        let byteRate = Int32(sampleRate * Int(numChannels) * Int(bitsPerSample) / 8)
        let blockAlign = Int16(numChannels * bitsPerSample / 8)
        let dataSize = Int32(samples.count * Int(blockAlign))
        let fileSize = 36 + dataSize

        var data = Data()

        // RIFF header
        data.append(contentsOf: "RIFF".utf8)
        data.append(contentsOf: withUnsafeBytes(of: fileSize.littleEndian) { Array($0) })
        data.append(contentsOf: "WAVE".utf8)

        // fmt chunk
        data.append(contentsOf: "fmt ".utf8)
        data.append(contentsOf: withUnsafeBytes(of: Int32(16).littleEndian) { Array($0) })
        data.append(contentsOf: withUnsafeBytes(of: Int16(1).littleEndian) { Array($0) }) // PCM
        data.append(contentsOf: withUnsafeBytes(of: numChannels.littleEndian) { Array($0) })
        data.append(contentsOf: withUnsafeBytes(of: Int32(sampleRate).littleEndian) { Array($0) })
        data.append(contentsOf: withUnsafeBytes(of: byteRate.littleEndian) { Array($0) })
        data.append(contentsOf: withUnsafeBytes(of: blockAlign.littleEndian) { Array($0) })
        data.append(contentsOf: withUnsafeBytes(of: bitsPerSample.littleEndian) { Array($0) })

        // data chunk
        data.append(contentsOf: "data".utf8)
        data.append(contentsOf: withUnsafeBytes(of: dataSize.littleEndian) { Array($0) })

        // Convert float samples to 16-bit integers
        for sample in samples {
            let clampedSample = max(-1.0, min(1.0, sample))
            let intSample = Int16(clampedSample * Float(Int16.max))
            data.append(contentsOf: withUnsafeBytes(of: intSample.littleEndian) { Array($0) })
        }

        return data
    }
}

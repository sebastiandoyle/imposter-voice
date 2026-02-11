import AVFoundation

class AudioEffectProcessor {

    enum VoiceEffect {
        case deep      // Lower pitch - mysterious
        case high      // Higher pitch - squeaky
        case robot     // Slight pitch + speed feel
        case anonymous // Classic voice disguise

        var pitchShift: Float {
            switch self {
            case .deep: return -400      // -400 cents (lower)
            case .high: return 500       // +500 cents (higher)
            case .robot: return -200     // Slight lower
            case .anonymous: return -300 // Medium lower
            }
        }

        var rate: Float {
            switch self {
            case .deep: return 1.0
            case .high: return 1.0
            case .robot: return 1.05     // Slightly faster
            case .anonymous: return 0.95 // Slightly slower
            }
        }
    }

    static func processAudio(inputURL: URL, effect: VoiceEffect, completion: @escaping (URL?) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                // Read source file
                let sourceFile = try AVAudioFile(forReading: inputURL)
                let format = sourceFile.processingFormat
                let frameCount = AVAudioFrameCount(sourceFile.length)

                // Create output URL
                let outputURL = FileManager.default.temporaryDirectory
                    .appendingPathComponent("processed_audio_\(UUID().uuidString).m4a")

                // Set up engine for manual rendering
                let engine = AVAudioEngine()
                let playerNode = AVAudioPlayerNode()
                let pitchEffect = AVAudioUnitTimePitch()

                // Configure pitch effect
                pitchEffect.pitch = effect.pitchShift
                pitchEffect.rate = effect.rate

                // Attach nodes
                engine.attach(playerNode)
                engine.attach(pitchEffect)

                // Connect: player -> pitch -> mainMixer
                engine.connect(playerNode, to: pitchEffect, format: format)
                engine.connect(pitchEffect, to: engine.mainMixerNode, format: format)

                // Enable manual rendering mode
                try engine.enableManualRenderingMode(.offline, format: format, maximumFrameCount: 4096)

                // Start engine
                try engine.start()

                // Schedule the audio file
                playerNode.scheduleFile(sourceFile, at: nil)
                playerNode.play()

                // Calculate output length (accounting for rate change)
                let outputFrameCount = AVAudioFrameCount(Double(frameCount) / Double(effect.rate))

                // Create output buffer
                guard let outputBuffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: outputFrameCount) else {
                    throw NSError(domain: "AudioProcessor", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to create output buffer"])
                }

                // Render in chunks
                let renderBuffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 4096)!
                var outputFramePosition: AVAudioFrameCount = 0

                while outputFramePosition < outputFrameCount {
                    let framesToRender = min(4096, outputFrameCount - outputFramePosition)
                    let status = try engine.renderOffline(framesToRender, to: renderBuffer)

                    switch status {
                    case .success:
                        // Copy rendered frames to output buffer
                        let framesToCopy = renderBuffer.frameLength
                        if framesToCopy > 0 {
                            for channel in 0..<Int(format.channelCount) {
                                let src = renderBuffer.floatChannelData![channel]
                                let dst = outputBuffer.floatChannelData![channel].advanced(by: Int(outputFramePosition))
                                memcpy(dst, src, Int(framesToCopy) * MemoryLayout<Float>.size)
                            }
                            outputFramePosition += framesToCopy
                        }

                    case .insufficientDataFromInputNode:
                        // Need more data, continue
                        break

                    case .cannotDoInCurrentContext:
                        // Try again
                        Thread.sleep(forTimeInterval: 0.01)

                    case .error:
                        throw NSError(domain: "AudioProcessor", code: 2, userInfo: [NSLocalizedDescriptionKey: "Render error"])

                    @unknown default:
                        break
                    }

                    // Check if player finished
                    if !playerNode.isPlaying && renderBuffer.frameLength == 0 {
                        break
                    }
                }

                outputBuffer.frameLength = outputFramePosition

                // Stop engine
                playerNode.stop()
                engine.stop()

                // Write output file
                let outputSettings: [String: Any] = [
                    AVFormatIDKey: kAudioFormatMPEG4AAC,
                    AVSampleRateKey: format.sampleRate,
                    AVNumberOfChannelsKey: format.channelCount,
                    AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
                ]

                let outputFile = try AVAudioFile(forWriting: outputURL, settings: outputSettings)
                try outputFile.write(from: outputBuffer)

                DispatchQueue.main.async {
                    completion(outputURL)
                }

            } catch {
                print("Audio processing error: \(error)")
                DispatchQueue.main.async {
                    completion(nil)
                }
            }
        }
    }
}

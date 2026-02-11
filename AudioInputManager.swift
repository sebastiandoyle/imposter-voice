import SwiftUI
import AVFoundation
import Combine

class AudioInputManager: ObservableObject {
    @Published var currentAmplitude: CGFloat = 0.0
    @Published var hasPermission: Bool = false
    @Published var isRecordingAudio: Bool = false

    private var audioEngine: AVAudioEngine?
    private var isListening = false

    // Audio file recording
    private var audioFile: AVAudioFile?
    private(set) var audioFileURL: URL?

    init() {
        checkPermission()
    }

    deinit {
        // Let the audio engine handle its own cleanup when released
        // Accessing inputNode during deinit can cause crashes
        if let engine = audioEngine, engine.isRunning {
            engine.stop()
        }
        audioEngine = nil
    }

    func checkPermission() {
        switch AVAudioSession.sharedInstance().recordPermission {
        case .granted:
            hasPermission = true
        case .denied:
            hasPermission = false
        case .undetermined:
            requestPermission()
        @unknown default:
            hasPermission = false
        }
    }

    func requestPermission() {
        AVAudioSession.sharedInstance().requestRecordPermission { [weak self] granted in
            DispatchQueue.main.async {
                self?.hasPermission = granted
                if granted {
                    self?.startListening()
                }
            }
        }
    }

    func startListening() {
        guard hasPermission, !isListening else { return }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetooth, .mixWithOthers])
            try session.setActive(true)

            audioEngine = AVAudioEngine()
            guard let audioEngine = audioEngine else { return }

            let inputNode = audioEngine.inputNode
            let format = inputNode.outputFormat(forBus: 0)

            // Install tap to read audio buffer
            inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
                self?.processAudioBuffer(buffer)
            }

            try audioEngine.start()
            isListening = true

        } catch {
            print("Audio engine error: \(error.localizedDescription)")
        }
    }

    func stopListening() {
        guard isListening else { return }

        audioEngine?.inputNode.removeTap(onBus: 0)
        audioEngine?.stop()
        audioEngine = nil
        isListening = false

        DispatchQueue.main.async {
            self.currentAmplitude = 0.0
        }
    }

    // MARK: - Audio File Recording

    func startRecordingAudio() {
        guard hasPermission else { return }

        // Create unique file URL
        let tempDir = FileManager.default.temporaryDirectory
        audioFileURL = tempDir.appendingPathComponent("imposter_audio_\(UUID().uuidString).m4a")

        guard let url = audioFileURL else { return }

        // Stop current listening to reconfigure
        let wasListening = isListening
        if wasListening {
            audioEngine?.inputNode.removeTap(onBus: 0)
            audioEngine?.stop()
        }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetooth, .mixWithOthers])
            try session.setActive(true)

            audioEngine = AVAudioEngine()
            guard let audioEngine = audioEngine else { return }

            let inputNode = audioEngine.inputNode
            let recordingFormat = inputNode.outputFormat(forBus: 0)

            // Create audio file for writing
            let settings: [String: Any] = [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVSampleRateKey: recordingFormat.sampleRate,
                AVNumberOfChannelsKey: recordingFormat.channelCount,
                AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
            ]

            audioFile = try AVAudioFile(forWriting: url, settings: settings)

            // Install tap for both amplitude and recording
            inputNode.installTap(onBus: 0, bufferSize: 4096, format: recordingFormat) { [weak self] buffer, _ in
                self?.processAudioBuffer(buffer)

                // Write to file
                if let audioFile = self?.audioFile, self?.isRecordingAudio == true {
                    do {
                        try audioFile.write(from: buffer)
                    } catch {
                        print("Error writing audio: \(error)")
                    }
                }
            }

            try audioEngine.start()
            isListening = true
            isRecordingAudio = true

        } catch {
            print("Failed to start audio recording: \(error)")
            audioFile = nil
            audioFileURL = nil
        }
    }

    func stopRecordingAudio() -> URL? {
        isRecordingAudio = false

        // Close the audio file
        audioFile = nil

        let url = audioFileURL
        return url
    }

    private func processAudioBuffer(_ buffer: AVAudioPCMBuffer) {
        guard let channelData = buffer.floatChannelData?[0] else { return }
        let frameLength = Int(buffer.frameLength)

        // Calculate RMS (Root Mean Square) for amplitude
        var sum: Float = 0
        for i in 0..<frameLength {
            let sample = channelData[i]
            sum += sample * sample
        }

        let rms = sqrt(sum / Float(frameLength))

        // Convert to a 0-1 scale with some amplification
        // Typical speech RMS is around 0.01-0.1
        let normalizedAmplitude = min(1.0, CGFloat(rms) * 10)

        // Apply some smoothing and minimum threshold
        let smoothedAmplitude = normalizedAmplitude > 0.05 ? normalizedAmplitude : 0.0

        DispatchQueue.main.async {
            // Smooth the transition
            self.currentAmplitude = self.currentAmplitude * 0.3 + smoothedAmplitude * 0.7
        }
    }
}

import SwiftUI
import AVFoundation
import UIKit

class VideoRenderer: ObservableObject {
    @Published var isRendering = false
    @Published var progress: Double = 0
    @Published var renderedVideoURL: URL?
    @Published var statusText: String = ""

    // Voice effect to apply - change this to customize!
    var voiceEffect: AudioEffectProcessor.VoiceEffect = .anonymous

    private let fps: Int32 = 30
    private let videoWidth: Int = 1080  // Portrait video for TikTok/Reels
    private let videoHeight: Int = 1920

    // MARK: - Solo Mode Video Rendering

    func renderVideo(from data: RecordingData, completion: @escaping (URL?) -> Void) {
        guard !isRendering else {
            completion(nil)
            return
        }

        isRendering = true
        progress = 0

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else {
                completion(nil)
                return
            }

            let outputURL = FileManager.default.temporaryDirectory
                .appendingPathComponent("imposter_video_\(UUID().uuidString).mp4")

            do {
                // Create asset writer
                let assetWriter = try AVAssetWriter(outputURL: outputURL, fileType: .mp4)

                let videoSettings: [String: Any] = [
                    AVVideoCodecKey: AVVideoCodecType.h264,
                    AVVideoWidthKey: self.videoWidth,
                    AVVideoHeightKey: self.videoHeight,
                    AVVideoCompressionPropertiesKey: [
                        AVVideoAverageBitRateKey: 8000000,
                        AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel
                    ]
                ]

                let videoInput = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
                videoInput.expectsMediaDataInRealTime = false

                let attributes: [String: Any] = [
                    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
                    kCVPixelBufferWidthKey as String: self.videoWidth,
                    kCVPixelBufferHeightKey as String: self.videoHeight,
                    kCVPixelBufferCGImageCompatibilityKey as String: true,
                    kCVPixelBufferCGBitmapContextCompatibilityKey as String: true
                ]

                let adaptor = AVAssetWriterInputPixelBufferAdaptor(
                    assetWriterInput: videoInput,
                    sourcePixelBufferAttributes: attributes
                )

                assetWriter.add(videoInput)
                assetWriter.startWriting()
                assetWriter.startSession(atSourceTime: .zero)

                // Render each frame
                let totalFrames = data.frames.count
                for (index, frame) in data.frames.enumerated() {
                    // Wait for input to be ready
                    while !videoInput.isReadyForMoreMediaData {
                        Thread.sleep(forTimeInterval: 0.01)
                    }

                    // Render this frame with expression state
                    if let pixelBuffer = self.renderFrame(
                        amplitude: frame.amplitude,
                        expressionState: frame.expressionState,
                        players: data.players,
                        selectedIndex: data.selectedPlayerIndex
                    ) {
                        let frameTime = CMTime(value: Int64(index), timescale: self.fps)
                        adaptor.append(pixelBuffer, withPresentationTime: frameTime)
                    }

                    // Update progress
                    DispatchQueue.main.async {
                        self.progress = Double(index) / Double(totalFrames)
                    }
                }

                videoInput.markAsFinished()

                assetWriter.finishWriting {
                    if assetWriter.status == .completed {
                        // Process audio with voice effect, then merge
                        if let audioURL = data.audioURL {
                            DispatchQueue.main.async {
                                self.statusText = "Applying voice effect..."
                            }

                            // Apply voice effect to audio
                            AudioEffectProcessor.processAudio(inputURL: audioURL, effect: self.voiceEffect) { processedAudioURL in
                                let audioToMerge = processedAudioURL ?? audioURL

                                DispatchQueue.main.async {
                                    self.statusText = "Merging audio..."
                                }

                                self.mergeAudio(videoURL: outputURL, audioURL: audioToMerge) { finalURL in
                                    // Clean up processed audio if it was created
                                    if let processed = processedAudioURL, processed != audioURL {
                                        try? FileManager.default.removeItem(at: processed)
                                    }

                                    DispatchQueue.main.async {
                                        self.isRendering = false
                                        self.progress = 1.0
                                        self.statusText = ""
                                        self.renderedVideoURL = finalURL
                                        completion(finalURL)
                                    }
                                }
                            }
                        } else {
                            DispatchQueue.main.async {
                                self.isRendering = false
                                self.progress = 1.0
                                self.statusText = ""
                                self.renderedVideoURL = outputURL
                                completion(outputURL)
                            }
                        }
                    } else {
                        DispatchQueue.main.async {
                            self.isRendering = false
                            self.statusText = ""
                            completion(nil)
                        }
                    }
                }

            } catch {
                print("Failed to create video: \(error)")
                DispatchQueue.main.async {
                    self.isRendering = false
                    completion(nil)
                }
            }
        }
    }

    // MARK: - Multiplayer Video Rendering

    func renderMultiplayerVideo(from data: RecordingData, completion: @escaping (URL?) -> Void) {
        guard !isRendering else {
            completion(nil)
            return
        }

        isRendering = true
        progress = 0

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else {
                completion(nil)
                return
            }

            let outputURL = FileManager.default.temporaryDirectory
                .appendingPathComponent("imposter_mp_video_\(UUID().uuidString).mp4")

            do {
                let assetWriter = try AVAssetWriter(outputURL: outputURL, fileType: .mp4)

                let videoSettings: [String: Any] = [
                    AVVideoCodecKey: AVVideoCodecType.h264,
                    AVVideoWidthKey: self.videoWidth,
                    AVVideoHeightKey: self.videoHeight,
                    AVVideoCompressionPropertiesKey: [
                        AVVideoAverageBitRateKey: 8000000,
                        AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel
                    ]
                ]

                let videoInput = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
                videoInput.expectsMediaDataInRealTime = false

                let attributes: [String: Any] = [
                    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
                    kCVPixelBufferWidthKey as String: self.videoWidth,
                    kCVPixelBufferHeightKey as String: self.videoHeight,
                    kCVPixelBufferCGImageCompatibilityKey as String: true,
                    kCVPixelBufferCGBitmapContextCompatibilityKey as String: true
                ]

                let adaptor = AVAssetWriterInputPixelBufferAdaptor(
                    assetWriterInput: videoInput,
                    sourcePixelBufferAttributes: attributes
                )

                assetWriter.add(videoInput)
                assetWriter.startWriting()
                assetWriter.startSession(atSourceTime: .zero)

                // Render each frame with per-player amplitudes and expression states
                let totalFrames = data.multiplayerFrames.count
                for (index, frame) in data.multiplayerFrames.enumerated() {
                    while !videoInput.isReadyForMoreMediaData {
                        Thread.sleep(forTimeInterval: 0.01)
                    }

                    if let pixelBuffer = self.renderMultiplayerFrame(
                        amplitudes: frame.amplitudes,
                        expressionStates: frame.expressionStates,
                        players: data.players,
                        selectedIndex: data.selectedPlayerIndex
                    ) {
                        let frameTime = CMTime(value: Int64(index), timescale: self.fps)
                        adaptor.append(pixelBuffer, withPresentationTime: frameTime)
                    }

                    DispatchQueue.main.async {
                        self.progress = Double(index) / Double(totalFrames)
                    }
                }

                videoInput.markAsFinished()

                assetWriter.finishWriting {
                    if assetWriter.status == .completed {
                        // For multiplayer, we don't apply voice effects (already mixed by Agora)
                        if let audioURL = data.audioURL {
                            DispatchQueue.main.async {
                                self.statusText = "Merging audio..."
                            }

                            self.mergeAudio(videoURL: outputURL, audioURL: audioURL) { finalURL in
                                DispatchQueue.main.async {
                                    self.isRendering = false
                                    self.progress = 1.0
                                    self.statusText = ""
                                    self.renderedVideoURL = finalURL
                                    completion(finalURL)
                                }
                            }
                        } else {
                            DispatchQueue.main.async {
                                self.isRendering = false
                                self.progress = 1.0
                                self.statusText = ""
                                self.renderedVideoURL = outputURL
                                completion(outputURL)
                            }
                        }
                    } else {
                        DispatchQueue.main.async {
                            self.isRendering = false
                            self.statusText = ""
                            completion(nil)
                        }
                    }
                }

            } catch {
                print("Failed to create multiplayer video: \(error)")
                DispatchQueue.main.async {
                    self.isRendering = false
                    completion(nil)
                }
            }
        }
    }

    // MARK: - Frame Rendering (Solo Mode)

    private func renderFrame(amplitude: CGFloat, expressionState: ExpressionState?, players: [PlayerData], selectedIndex: Int) -> CVPixelBuffer? {
        let size = CGSize(width: videoWidth, height: videoHeight)

        // Create image context
        UIGraphicsBeginImageContextWithOptions(size, true, 1.0)
        guard let context = UIGraphicsGetCurrentContext() else {
            UIGraphicsEndImageContext()
            return nil
        }

        // Draw background
        let backgroundColor = UIColor(red: 15/255, green: 15/255, blue: 35/255, alpha: 1)
        context.setFillColor(backgroundColor.cgColor)
        context.fill(CGRect(origin: .zero, size: size))

        // Draw header
        drawHeader(in: context, size: size)

        // Draw player grid
        drawPlayerGrid(in: context, size: size, players: players, selectedIndex: selectedIndex, amplitude: amplitude, expressionState: expressionState)

        // Draw REC indicator
        drawRecIndicator(in: context, size: size)

        guard let image = UIGraphicsGetImageFromCurrentImageContext(),
              let cgImage = image.cgImage else {
            UIGraphicsEndImageContext()
            return nil
        }
        UIGraphicsEndImageContext()

        // Convert to pixel buffer
        return createPixelBuffer(from: cgImage)
    }

    // MARK: - Frame Rendering (Multiplayer Mode)

    private func renderMultiplayerFrame(amplitudes: [Int: CGFloat], expressionStates: [Int: ExpressionState]?, players: [PlayerData], selectedIndex: Int) -> CVPixelBuffer? {
        let size = CGSize(width: videoWidth, height: videoHeight)

        UIGraphicsBeginImageContextWithOptions(size, true, 1.0)
        guard let context = UIGraphicsGetCurrentContext() else {
            UIGraphicsEndImageContext()
            return nil
        }

        // Draw background
        let backgroundColor = UIColor(red: 15/255, green: 15/255, blue: 35/255, alpha: 1)
        context.setFillColor(backgroundColor.cgColor)
        context.fill(CGRect(origin: .zero, size: size))

        // Draw header
        drawHeader(in: context, size: size)

        // Draw player grid with per-player amplitudes and expressions
        drawMultiplayerGrid(in: context, size: size, players: players, selectedIndex: selectedIndex, amplitudes: amplitudes, expressionStates: expressionStates)

        // Draw REC indicator
        drawRecIndicator(in: context, size: size)

        guard let image = UIGraphicsGetImageFromCurrentImageContext(),
              let cgImage = image.cgImage else {
            UIGraphicsEndImageContext()
            return nil
        }
        UIGraphicsEndImageContext()

        return createPixelBuffer(from: cgImage)
    }

    // MARK: - Drawing Helpers

    private func drawHeader(in context: CGContext, size: CGSize) {
        let title = "IMPOSTER VOICE CALL"
        let attributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 48, weight: .bold),
            .foregroundColor: UIColor.white
        ]
        let titleSize = title.size(withAttributes: attributes)
        let titleRect = CGRect(
            x: (size.width - titleSize.width) / 2,
            y: 80,
            width: titleSize.width,
            height: titleSize.height
        )
        title.draw(in: titleRect, withAttributes: attributes)

        // Subtitle
        let subtitle = "Can you spot the imposter?"
        let subtitleAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 28, weight: .medium),
            .foregroundColor: UIColor.white.withAlphaComponent(0.7)
        ]
        let subtitleSize = subtitle.size(withAttributes: subtitleAttrs)
        let subtitleRect = CGRect(
            x: (size.width - subtitleSize.width) / 2,
            y: 140,
            width: subtitleSize.width,
            height: subtitleSize.height
        )
        subtitle.draw(in: subtitleRect, withAttributes: subtitleAttrs)
    }

    private func drawPlayerGrid(in context: CGContext, size: CGSize, players: [PlayerData], selectedIndex: Int, amplitude: CGFloat, expressionState: ExpressionState?) {
        let cardWidth: CGFloat = 480
        let cardHeight: CGFloat = 520
        let spacing: CGFloat = 30
        let gridWidth = cardWidth * 2 + spacing
        let gridHeight = cardHeight * 2 + spacing
        let startX = (size.width - gridWidth) / 2
        let startY = (size.height - gridHeight) / 2 - 50

        for (index, player) in players.enumerated() {
            let row = index / 2
            let col = index % 2

            let x = startX + CGFloat(col) * (cardWidth + spacing)
            let y = startY + CGFloat(row) * (cardHeight + spacing)

            let isSelected = index == selectedIndex
            let isSpeaking = isSelected && amplitude > 0.05
            let playerAmplitude = isSelected ? amplitude : 0
            let playerExpression = isSelected ? expressionState : nil

            drawPlayerCard(
                in: context,
                rect: CGRect(x: x, y: y, width: cardWidth, height: cardHeight),
                player: player,
                isSelected: isSelected,
                isSpeaking: isSpeaking,
                amplitude: playerAmplitude,
                expressionState: playerExpression
            )
        }
    }

    private func drawMultiplayerGrid(in context: CGContext, size: CGSize, players: [PlayerData], selectedIndex: Int, amplitudes: [Int: CGFloat], expressionStates: [Int: ExpressionState]?) {
        let cardWidth: CGFloat = 480
        let cardHeight: CGFloat = 520
        let spacing: CGFloat = 30
        let gridWidth = cardWidth * 2 + spacing
        let gridHeight = cardHeight * 2 + spacing
        let startX = (size.width - gridWidth) / 2
        let startY = (size.height - gridHeight) / 2 - 50

        for (index, player) in players.enumerated() {
            let row = index / 2
            let col = index % 2

            let x = startX + CGFloat(col) * (cardWidth + spacing)
            let y = startY + CGFloat(row) * (cardHeight + spacing)

            let isSelected = index == selectedIndex
            let playerAmplitude = amplitudes[index] ?? 0
            let isSpeaking = playerAmplitude > 0.05
            let playerExpression = expressionStates?[index]

            drawPlayerCard(
                in: context,
                rect: CGRect(x: x, y: y, width: cardWidth, height: cardHeight),
                player: player,
                isSelected: isSelected,
                isSpeaking: isSpeaking,
                amplitude: playerAmplitude,
                expressionState: playerExpression
            )
        }
    }

    private func drawPlayerCard(in context: CGContext, rect: CGRect, player: PlayerData, isSelected: Bool, isSpeaking: Bool, amplitude: CGFloat, expressionState: ExpressionState?) {
        // Card background
        let cardBG = UIColor(red: 30/255, green: 30/255, blue: 63/255, alpha: 1)
        let path = UIBezierPath(roundedRect: rect, cornerRadius: 40)
        context.setFillColor(cardBG.cgColor)
        context.addPath(path.cgPath)
        context.fillPath()

        // Border
        let borderColor = isSelected
            ? UIColor(red: 34/255, green: 197/255, blue: 94/255, alpha: 1)
            : (isSpeaking ? UIColor(red: 99/255, green: 102/255, blue: 241/255, alpha: 0.5) : UIColor.white.withAlphaComponent(0.1))
        context.setStrokeColor(borderColor.cgColor)
        context.setLineWidth(isSelected ? 4 : 2)
        context.addPath(path.cgPath)
        context.strokePath()

        // Word label at top
        let wordY = rect.minY + 30
        drawWordLabel(in: context, centerX: rect.midX, y: wordY, word: player.word, isImposter: player.isImposter)

        // Face
        let faceSize: CGFloat = 200
        let faceY = rect.minY + 120
        drawFace(in: context, centerX: rect.midX, centerY: faceY + faceSize/2, size: faceSize, color: player.faceColor, expressionState: expressionState, isSpeaking: isSpeaking)

        // Name
        let nameY = faceY + faceSize + 30
        drawName(in: context, centerX: rect.midX, y: nameY, name: player.name, isSelected: isSelected)

        // Speaking indicator
        if isSpeaking {
            let speakingY = nameY + 50
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 24, weight: .medium),
                .foregroundColor: UIColor(red: 99/255, green: 102/255, blue: 241/255, alpha: 1)
            ]
            let text = "Speaking"
            let textSize = text.size(withAttributes: attrs)
            text.draw(at: CGPoint(x: rect.midX - textSize.width/2, y: speakingY), withAttributes: attrs)
        }
    }

    private func drawWordLabel(in context: CGContext, centerX: CGFloat, y: CGFloat, word: String, isImposter: Bool) {
        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 28, weight: .heavy),
            .foregroundColor: isImposter ? UIColor(red: 239/255, green: 68/255, blue: 68/255, alpha: 1) : UIColor.white
        ]
        let textSize = word.size(withAttributes: attrs)
        let padding: CGFloat = 24

        // Background pill
        let pillRect = CGRect(
            x: centerX - textSize.width/2 - padding,
            y: y,
            width: textSize.width + padding * 2,
            height: textSize.height + 16
        )
        let pillPath = UIBezierPath(roundedRect: pillRect, cornerRadius: pillRect.height/2)

        let bgColor = isImposter
            ? UIColor(red: 239/255, green: 68/255, blue: 68/255, alpha: 0.2)
            : UIColor.white.withAlphaComponent(0.1)
        context.setFillColor(bgColor.cgColor)
        context.addPath(pillPath.cgPath)
        context.fillPath()

        // Border
        let borderColor = isImposter
            ? UIColor(red: 239/255, green: 68/255, blue: 68/255, alpha: 0.5)
            : UIColor.white.withAlphaComponent(0.2)
        context.setStrokeColor(borderColor.cgColor)
        context.setLineWidth(2)
        context.addPath(pillPath.cgPath)
        context.strokePath()

        // Text
        word.draw(at: CGPoint(x: centerX - textSize.width/2, y: y + 8), withAttributes: attrs)
    }

    private func drawFace(in context: CGContext, centerX: CGFloat, centerY: CGFloat, size: CGFloat, color: Color, expressionState: ExpressionState?, isSpeaking: Bool) {
        let uiColor = UIColor(color)

        // Use expression state or default neutral expression
        let state = expressionState ?? ExpressionState()

        // Face circle
        let faceRect = CGRect(x: centerX - size/2, y: centerY - size/2, width: size, height: size)
        context.setFillColor(uiColor.cgColor)
        context.fillEllipse(in: faceRect)

        // Glow ring when speaking
        if isSpeaking {
            context.setStrokeColor(UIColor(red: 99/255, green: 102/255, blue: 241/255, alpha: 0.8).cgColor)
            context.setLineWidth(8)
            let glowRect = faceRect.insetBy(dx: -8, dy: -8)
            context.strokeEllipse(in: glowRect)
        }

        // Eyes with squint from expression state
        let eyeWidth: CGFloat = 36
        let eyeHeight: CGFloat = 44 * state.eyeSquint
        let eyeY = centerY - 4
        let eyeSpacing: CGFloat = 36

        // Left eye
        context.setFillColor(UIColor.white.cgColor)
        let leftEyeRect = CGRect(x: centerX - eyeSpacing - eyeWidth/2, y: eyeY - eyeHeight/2, width: eyeWidth, height: eyeHeight)
        context.fillEllipse(in: leftEyeRect)

        // Left pupil
        context.setFillColor(UIColor.black.cgColor)
        let pupilSize: CGFloat = 20
        context.fillEllipse(in: CGRect(x: centerX - eyeSpacing - pupilSize/2, y: eyeY - pupilSize/2 + 4, width: pupilSize, height: pupilSize))

        // Right eye
        context.setFillColor(UIColor.white.cgColor)
        let rightEyeRect = CGRect(x: centerX + eyeSpacing - eyeWidth/2, y: eyeY - eyeHeight/2, width: eyeWidth, height: eyeHeight)
        context.fillEllipse(in: rightEyeRect)

        // Right pupil
        context.setFillColor(UIColor.black.cgColor)
        context.fillEllipse(in: CGRect(x: centerX + eyeSpacing - pupilSize/2, y: eyeY - pupilSize/2 + 4, width: pupilSize, height: pupilSize))

        // Eyebrows - using independent angles from expression state
        let eyebrowY = eyeY - eyeHeight/2 - 20 + state.eyebrowOffset
        let eyebrowWidth: CGFloat = 44
        let eyebrowHeight: CGFloat = 10

        // Convert degrees to radians for CoreGraphics
        let leftEyebrowRadians = CGFloat(-state.leftEyebrowAngle) * .pi / 180
        let rightEyebrowRadians = CGFloat(state.rightEyebrowAngle) * .pi / 180

        context.setFillColor(UIColor.black.withAlphaComponent(0.8).cgColor)

        // Left eyebrow (independent angle)
        context.saveGState()
        context.translateBy(x: centerX - eyeSpacing + eyebrowWidth/2, y: eyebrowY)
        context.rotate(by: leftEyebrowRadians)
        let leftBrowRect = CGRect(x: -eyebrowWidth/2, y: -eyebrowHeight/2, width: eyebrowWidth, height: eyebrowHeight)
        let leftBrowPath = UIBezierPath(roundedRect: leftBrowRect, cornerRadius: 4)
        context.addPath(leftBrowPath.cgPath)
        context.fillPath()
        context.restoreGState()

        // Right eyebrow (independent angle - can differ from left for asymmetric expressions)
        context.saveGState()
        context.translateBy(x: centerX + eyeSpacing - eyebrowWidth/2, y: eyebrowY)
        context.rotate(by: rightEyebrowRadians)
        let rightBrowRect = CGRect(x: -eyebrowWidth/2, y: -eyebrowHeight/2, width: eyebrowWidth, height: eyebrowHeight)
        let rightBrowPath = UIBezierPath(roundedRect: rightBrowRect, cornerRadius: 4)
        context.addPath(rightBrowPath.cgPath)
        context.fillPath()
        context.restoreGState()

        // Mouth - using mouthOpen from expression state
        let mouthY = centerY + 56
        let mouthWidth: CGFloat = 70
        let mouthHeight: CGFloat = state.mouthOpen + 5

        context.setFillColor(UIColor.black.withAlphaComponent(0.85).cgColor)
        let mouthRect = CGRect(x: centerX - mouthWidth/2, y: mouthY - mouthHeight/2, width: mouthWidth, height: mouthHeight)
        let mouthPath = UIBezierPath(roundedRect: mouthRect, cornerRadius: mouthHeight/3)
        context.addPath(mouthPath.cgPath)
        context.fillPath()

        // Teeth when mouth is open enough
        if mouthHeight > 17 { // state.mouthOpen > 12
            context.setFillColor(UIColor.white.cgColor)
            let teethRect = CGRect(x: centerX - 25, y: mouthY - mouthHeight/2 + 4, width: 50, height: 12)
            let teethPath = UIBezierPath(roundedRect: teethRect, cornerRadius: 4)
            context.addPath(teethPath.cgPath)
            context.fillPath()
        }
    }

    private func drawName(in context: CGContext, centerX: CGFloat, y: CGFloat, name: String, isSelected: Bool) {
        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 36, weight: .bold),
            .foregroundColor: UIColor.white
        ]
        let textSize = name.size(withAttributes: attrs)
        name.draw(at: CGPoint(x: centerX - textSize.width/2, y: y), withAttributes: attrs)

        // YOU badge
        if isSelected {
            let badgeText = "YOU"
            let badgeAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 20, weight: .black),
                .foregroundColor: UIColor.white
            ]
            let badgeSize = badgeText.size(withAttributes: badgeAttrs)
            let badgeX = centerX + textSize.width/2 + 12
            let badgeRect = CGRect(x: badgeX, y: y + 4, width: badgeSize.width + 16, height: badgeSize.height + 8)

            let badgePath = UIBezierPath(roundedRect: badgeRect, cornerRadius: badgeRect.height/2)
            context.setFillColor(UIColor(red: 34/255, green: 197/255, blue: 94/255, alpha: 1).cgColor)
            context.addPath(badgePath.cgPath)
            context.fillPath()

            badgeText.draw(at: CGPoint(x: badgeX + 8, y: y + 8), withAttributes: badgeAttrs)
        }
    }

    private func drawRecIndicator(in context: CGContext, size: CGSize) {
        let y = size.height - 120

        // Red dot
        context.setFillColor(UIColor(red: 239/255, green: 68/255, blue: 68/255, alpha: 1).cgColor)
        context.fillEllipse(in: CGRect(x: size.width/2 - 50, y: y, width: 24, height: 24))

        // REC text
        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 28, weight: .bold),
            .foregroundColor: UIColor(red: 239/255, green: 68/255, blue: 68/255, alpha: 1)
        ]
        "REC".draw(at: CGPoint(x: size.width/2 - 15, y: y - 2), withAttributes: attrs)
    }

    // MARK: - Helpers

    private func createPixelBuffer(from cgImage: CGImage) -> CVPixelBuffer? {
        let width = cgImage.width
        let height = cgImage.height

        var pixelBuffer: CVPixelBuffer?
        let attrs: [String: Any] = [
            kCVPixelBufferCGImageCompatibilityKey as String: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey as String: true,
            kCVPixelBufferIOSurfacePropertiesKey as String: [:]
        ]

        let status = CVPixelBufferCreate(
            kCFAllocatorDefault,
            width,
            height,
            kCVPixelFormatType_32BGRA,
            attrs as CFDictionary,
            &pixelBuffer
        )

        guard status == kCVReturnSuccess, let buffer = pixelBuffer else { return nil }

        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }

        guard let pixelData = CVPixelBufferGetBaseAddress(buffer) else { return nil }

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(
            data: pixelData,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        ) else { return nil }

        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        return buffer
    }

    private func mergeAudio(videoURL: URL, audioURL: URL, completion: @escaping (URL?) -> Void) {
        let composition = AVMutableComposition()
        let videoAsset = AVAsset(url: videoURL)
        let audioAsset = AVAsset(url: audioURL)

        guard let videoTrack = videoAsset.tracks(withMediaType: .video).first else {
            completion(videoURL)
            return
        }

        do {
            let compositionVideoTrack = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)
            try compositionVideoTrack?.insertTimeRange(CMTimeRange(start: .zero, duration: videoAsset.duration), of: videoTrack, at: .zero)

            if let audioTrack = audioAsset.tracks(withMediaType: .audio).first {
                let compositionAudioTrack = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)
                let duration = min(videoAsset.duration, audioAsset.duration)
                try compositionAudioTrack?.insertTimeRange(CMTimeRange(start: .zero, duration: duration), of: audioTrack, at: .zero)
            }

            let outputURL = FileManager.default.temporaryDirectory.appendingPathComponent("imposter_final_\(UUID().uuidString).mp4")

            guard let exporter = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetHighestQuality) else {
                completion(videoURL)
                return
            }

            exporter.outputURL = outputURL
            exporter.outputFileType = .mp4
            exporter.shouldOptimizeForNetworkUse = true

            exporter.exportAsynchronously {
                if exporter.status == .completed {
                    try? FileManager.default.removeItem(at: videoURL)
                    completion(outputURL)
                } else {
                    completion(videoURL)
                }
            }
        } catch {
            completion(videoURL)
        }
    }
}

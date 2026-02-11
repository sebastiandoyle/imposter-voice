# ImposterVoice

Real-time voice effects for iOS. Pitch shift, robot, chipmunk, deep bass — all processed live through the microphone with zero latency compromises. Built for the Imposter party game but works standalone.

## Features

- **4 voice effects** — pitch shift, robotic, chipmunk, deep
- **Real-time processing** — hear the effect as you speak
- **Offline rendering** — record and export transformed audio
- **Waveform visualization** — live audio level display
- **Zero external dependencies** — pure AVFoundation

## Tech Stack

- SwiftUI
- AVFoundation
- AVAudioEngine + AVAudioUnitTimePitch
- Accelerate framework for DSP
- Core Audio

## Getting Started

```bash
git clone https://github.com/sebastiandoyle/imposter-voice.git
cd imposter-voice
open *.xcodeproj
```

Requires Xcode 15+, iOS 17+, and microphone access.

## How It Works

Audio flows through an `AVAudioEngine` graph: microphone input → effect node → output tap. The pitch shifting uses `AVAudioUnitTimePitch` for real-time transformation, while the offline renderer captures the processed buffer chain for export. The waveform visualization taps the output node at 60fps for level metering.

## License

MIT

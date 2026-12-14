# AuraWave

**AuraWave** is a zero-backend, 100% on-device iOS ambient soundscape and brainwave frequency mixer built with SwiftUI and real-time `AVAudioEngine` DSP synthesis. Every sound layer and brainwave tone is procedurally generated on the fly—no bundled MP3 files, no accounts, no network calls, and zero third-party dependencies.

## Features

- **6 One-Tap Contextual Modes** — Sleep (*Ngủ sâu*), Reading (*Đọc sách*), Deep Focus (*Tập trung*), Meditation (*Thiền định*), Relax (*Thư giãn*), and Power Nap (*Chợp mắt*), paired with a time-of-day smart recommendation.
- **8-Layer Real-Time Ambient Mixer** — Independently toggle and balance 8 procedurally synthesized soundscapes: Rain, Wind, Ocean Waves, Campfire, Stream, Night Forest, Pink Noise, and Brown Noise.
- **Brainwave Frequency Generator** — Synthesize Delta, Theta, Alpha, Beta, and Gamma bands with adjustable beat and carrier frequencies. Supports **Binaural Beats** (with automatic headphone detection), speaker-friendly **Isochronic Tones**, and automatic **Frequency Ramp** transitions (such as an Alpha → Delta descent for sleep).
- **Background Audio & Lock Screen Controls** — Runs seamlessly in the background (`AVAudioSession` `.playback`, `UIBackgroundModes: audio`) with Lock Screen & Control Center playback controls (`MPNowPlayingInfoCenter`, `MPRemoteCommandCenter`), plus an optional **Mix with other apps** (`mixWithOthers`) mode to layer ambient soundscapes over Spotify, YouTube, podcasts, or audiobooks.
- **Sleep & Pomodoro Focus Timers** — Configurable sleep timer (15–90 minutes or custom duration) with smooth fade-out, alongside a built-in Pomodoro focus timer with gentle synthesized chime transitions.
- **Saved Mixes & Listening Stats** — Save custom sound + brainwave presets locally and track your 7-day listening history and streak using Swift Charts, persisted as JSON in the app's Documents directory.

## Usage

1. Open **Modes** to pick a one-tap contextual preset (or accept the time-of-day suggestion).
2. Switch to **Mixer** to fine-tune individual ambient layers, adjust brainwave band/beat/carrier frequencies, toggle Binaural vs. Isochronic mode, or enable Frequency Ramp.
3. Open **Timer** to start a fade-out Sleep Timer or a Pomodoro Focus session.
4. Visit **Library** to save favorite mixes, reload custom presets, and review your 7-day listening trends.
5. Toggle **Mix with other apps** when you want AuraWave to play underneath music, videos, or audiobooks.

## Requirements

- **iOS 16.0+** (iPhone and iPad, arm64)
- **Xcode 15+** and **XcodeGen** (for local builds)
- Headphones recommended for Binaural Beats (Isochronic Tones work over built-in speakers)

## Project Structure

```text
AuraWave/
├── project.yml
├── .github/workflows/build-ipa.yml
└── AuraWave/
    ├── Info.plist
    ├── Resources/
    │   └── Assets.xcassets/
    └── Sources/
        ├── App/
        │   └── AuraWaveApp.swift
        ├── Models/
        │   ├── SoundLayer.swift
        │   ├── BrainwaveModels.swift
        │   ├── SoundMode.swift
        │   ├── SavedMix.swift
        │   └── SessionModels.swift
        ├── Services/
        │   ├── SoundSynthesizerEngine.swift
        │   ├── NowPlayingController.swift
        │   ├── MixStorageService.swift
        │   └── AudioPlayerViewModel.swift
        └── Views/
            ├── Theme.swift
            ├── ContentView.swift
            ├── ModesView.swift
            ├── MixerView.swift
            ├── TimerView.swift
            ├── LibraryStatsView.swift
            ├── SaveMixSheet.swift
            └── Components/
                ├── AuraOrbView.swift
                └── MiniPlayerBar.swift
```

## CI / Automated Builds

GitHub Actions ([.github/workflows/build-ipa.yml](.github/workflows/build-ipa.yml)) automatically builds an unsigned `.ipa` on `macos-15` using XcodeGen and `xcodebuild`:

- **Every push to `main`, pull request, or manual dispatch**: uploads the `AuraWave-ipa` artifact (retained for 30 days).
- **Version tags (`v*`)**: creates a GitHub Release with `AuraWave-unsigned.ipa` attached and auto-generated release notes.

## Download

- **Releases**: Download `AuraWave-unsigned.ipa` from the latest entry on the repository's **Releases** page.
- **CI Artifacts**: Open **Actions → Build unsigned IPA**, select the latest run, and download the `AuraWave-ipa` artifact.

## Install on iOS

Because the CI package is unsigned, install it with one of the following methods:

- **AltStore / Sideloadly**: Import `AuraWave-unsigned.ipa` and sign with your Apple ID. Note that apps signed with a free Apple ID expire after **7 days** and must be refreshed.
- **TrollStore** (supported iOS versions): Share `AuraWave-unsigned.ipa` directly to TrollStore for permanent installation.
- **Re-sign with `zsign` or Xcode**: Sign `AuraWave-unsigned.ipa` with your own certificate and provisioning profile using `zsign`, or build and run directly onto your device from Xcode.

## Build Locally

```bash
brew install xcodegen
xcodegen generate
open AuraWave.xcodeproj
```

Select your development team under **Signing & Capabilities** in Xcode, choose your iOS device or simulator, and press **Run** (`⌘R`).

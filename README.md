# AuraWave

**AuraWave** is a zero-backend, 100% on-device iOS ambient soundscape and brainwave frequency mixer built with SwiftUI and `AVAudioEngine`. Nature ambience comes from 15 bundled, seamlessly looping field recordings; brainwave tones and colored noise are synthesized in real time. No accounts, no network calls, zero third-party dependencies.

## Features

- **6 One-Tap Contextual Modes** — Sleep (*Ngủ sâu*), Reading (*Đọc sách*), Deep Focus (*Tập trung*), Meditation (*Thiền định*), Relax (*Thư giãn*), and Power Nap (*Chợp mắt*), paired with a time-of-day smart recommendation.
- **17-Layer Ambient Mixer** — 15 real recordings (light rain, rain on window, heavy rain, thunderstorm, wind, wind in trees, ocean waves, river, birds, night crickets, campfire, café, wind chimes, train, vinyl crackle) plus synthesized pink and brown noise, grouped by category in a tile grid with per-layer volume. Loops are gapless (streamed from disk with `AVAudioPlayerNode`) and loudness-matched.
- **Full-Screen Player** — Animated aura orb, one-tap sleep timer using each mode's recommended duration (+15 min / cancel), quick access to the mixer; opened from the mini player on every tab.
- **Accessible by Design** — Dynamic Type, Reduce Motion support, 44 pt touch targets, first-run onboarding with headphone tips and safety notice, dedicated Settings screen.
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
├── SOUND_CREDITS.md
├── tools/audio/                    # loop + loudness processing scripts (ffmpeg)
├── .github/workflows/build-ipa.yml
└── AuraWave/
    ├── Info.plist
    ├── Resources/
    │   ├── Assets.xcassets/
    │   └── Sounds/              # 15 seamless .m4a loops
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
        │   ├── SoundSynthesizerEngine.swift   # tones, noise, chime + ambient players
        │   ├── AmbientLoopPlayer.swift        # gapless streamed loop per recording
        │   ├── NowPlayingController.swift
        │   ├── MixStorageService.swift
        │   └── AudioPlayerViewModel.swift
        └── Views/
            ├── Theme.swift
            ├── ContentView.swift
            ├── ModesView.swift
            ├── PlayerView.swift
            ├── OnboardingView.swift
            ├── SettingsView.swift
            ├── MixerView.swift
            ├── TimerView.swift
            ├── LibraryStatsView.swift
            ├── SaveMixSheet.swift
            └── Components/
                ├── AuraOrbView.swift
                └── MiniPlayerBar.swift
```

## Sound Credits

Ambient recordings come from the open-source projects [Moodist](https://github.com/remvze/moodist) and [Blanket](https://github.com/rafaelmardojai/blanket) (CC0, public domain or Pixabay Content License — no attribution required). Per-file sources and processing details: [`SOUND_CREDITS.md`](SOUND_CREDITS.md). Re-processing scripts: `tools/audio/`.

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

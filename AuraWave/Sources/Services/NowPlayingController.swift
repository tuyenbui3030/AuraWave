import Foundation
import MediaPlayer

final class NowPlayingController {
    var onPlay: (() -> Void)?
    var onPause: (() -> Void)?
    var onTogglePlayPause: (() -> Void)?
    var onNextMode: (() -> Void)?
    var onPreviousMode: (() -> Void)?

    private var isConfigured: Bool = false
    private var commandTargets: [(MPRemoteCommand, Any)] = []

    init() {}

    deinit {
        for (command, target) in commandTargets {
            command.removeTarget(target)
        }
        commandTargets.removeAll()
    }

    func setupRemoteCommands() {
        guard !isConfigured else { return }
        isConfigured = true

        let commandCenter = MPRemoteCommandCenter.shared()

        commandCenter.playCommand.isEnabled = true
        let playTarget = commandCenter.playCommand.addTarget { [weak self] _ in
            DispatchQueue.main.async {
                self?.onPlay?()
            }
            return .success
        }
        commandTargets.append((commandCenter.playCommand, playTarget))

        commandCenter.pauseCommand.isEnabled = true
        let pauseTarget = commandCenter.pauseCommand.addTarget { [weak self] _ in
            DispatchQueue.main.async {
                self?.onPause?()
            }
            return .success
        }
        commandTargets.append((commandCenter.pauseCommand, pauseTarget))

        commandCenter.togglePlayPauseCommand.isEnabled = true
        let toggleTarget = commandCenter.togglePlayPauseCommand.addTarget { [weak self] _ in
            DispatchQueue.main.async {
                self?.onTogglePlayPause?()
            }
            return .success
        }
        commandTargets.append((commandCenter.togglePlayPauseCommand, toggleTarget))

        commandCenter.nextTrackCommand.isEnabled = true
        let nextTarget = commandCenter.nextTrackCommand.addTarget { [weak self] _ in
            DispatchQueue.main.async {
                self?.onNextMode?()
            }
            return .success
        }
        commandTargets.append((commandCenter.nextTrackCommand, nextTarget))

        commandCenter.previousTrackCommand.isEnabled = true
        let previousTarget = commandCenter.previousTrackCommand.addTarget { [weak self] _ in
            DispatchQueue.main.async {
                self?.onPreviousMode?()
            }
            return .success
        }
        commandTargets.append((commandCenter.previousTrackCommand, previousTarget))
    }

    func updateNowPlaying(
        title: String,
        subtitle: String,
        isPlaying: Bool,
        elapsedSeconds: TimeInterval? = nil,
        totalSeconds: TimeInterval? = nil
    ) {
        let artist = subtitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "AuraWave"
            : subtitle

        var info: [String: Any] = [
            MPMediaItemPropertyTitle: title,
            MPMediaItemPropertyArtist: artist,
            MPMediaItemPropertyAlbumTitle: "AuraWave",
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0,
            MPNowPlayingInfoPropertyDefaultPlaybackRate: 1.0
        ]

        if let totalSeconds = totalSeconds, totalSeconds.isFinite, totalSeconds > 0.0 {
            info[MPMediaItemPropertyPlaybackDuration] = totalSeconds
            info[MPNowPlayingInfoPropertyIsLiveStream] = false
            if let elapsedSeconds = elapsedSeconds, elapsedSeconds.isFinite {
                info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = min(max(elapsedSeconds, 0.0), totalSeconds)
            } else {
                info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = 0.0
            }
        } else {
            info[MPNowPlayingInfoPropertyIsLiveStream] = true
            if let elapsedSeconds = elapsedSeconds, elapsedSeconds.isFinite {
                info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = max(elapsedSeconds, 0.0)
            }
        }

        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    func clearNowPlaying() {
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    }
}

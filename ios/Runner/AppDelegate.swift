import Flutter
import MediaPlayer
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate {
  private var nowPlaying: NowPlayingBridge?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    if #available(iOS 10.0, *) {
      UNUserNotificationCenter.current().delegate = self as? UNUserNotificationCenterDelegate
    }
    GeneratedPluginRegistrant.register(with: self)
    if let registrar = self.registrar(forPlugin: "SanctuaryNowPlaying") {
      nowPlaying = NowPlayingBridge(registrar: registrar)
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}

/// Lock screen, Control Center and headset controls for the whole soundscape.
/// Dart owns playback; this only displays its state and forwards commands.
private final class NowPlayingBridge {
  private let channel: FlutterMethodChannel
  private let artwork: MPMediaItemArtwork?
  private var isActive = false

  init(registrar: FlutterPluginRegistrar) {
    channel = FlutterMethodChannel(
      name: "sanctuary/now_playing",
      binaryMessenger: registrar.messenger()
    )
    let assetKey = registrar.lookupKey(forAsset: "assets/images/app_icon.jpg")
    if let path = Bundle.main.path(forResource: assetKey, ofType: nil),
      let image = UIImage(contentsOfFile: path)
    {
      artwork = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
    } else {
      artwork = nil
    }

    let center = MPRemoteCommandCenter.shared()
    forward(center.playCommand, as: "play")
    forward(center.pauseCommand, as: "pause")
    forward(center.togglePlayPauseCommand, as: "toggle")
    // Looping mixes have no tracks to skip or timeline to scrub.
    let unsupported: [MPRemoteCommand] = [
      center.nextTrackCommand, center.previousTrackCommand,
      center.skipForwardCommand, center.skipBackwardCommand,
      center.seekForwardCommand, center.seekBackwardCommand,
      center.changePlaybackPositionCommand,
    ]
    unsupported.forEach { $0.isEnabled = false }
    setActive(false)

    channel.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "update":
        guard let info = call.arguments as? [String: Any],
          let title = info["title"] as? String,
          let playing = info["playing"] as? Bool
        else {
          result(
            FlutterError(code: "invalid_arguments", message: nil, details: nil))
          return
        }
        self?.update(info, title: title, playing: playing)
        result(nil)
      case "clear":
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        self?.setActive(false)
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func forward(_ command: MPRemoteCommand, as method: String) {
    command.addTarget { [weak self] _ in
      guard let self = self, self.isActive else {
        return .noActionableNowPlayingItem
      }
      // Flutter channels must be called on the main thread.
      DispatchQueue.main.async {
        self.channel.invokeMethod(method, arguments: nil)
      }
      return .success
    }
  }

  private func setActive(_ active: Bool) {
    isActive = active
    let center = MPRemoteCommandCenter.shared()
    center.playCommand.isEnabled = active
    center.pauseCommand.isEnabled = active
    center.togglePlayPauseCommand.isEnabled = active
  }

  private func update(_ info: [String: Any], title: String, playing: Bool) {
    var nowPlaying: [String: Any] = [
      MPMediaItemPropertyTitle: title,
      MPMediaItemPropertyArtist: info["subtitle"] as? String ?? "",
      MPNowPlayingInfoPropertyDefaultPlaybackRate: 1.0,
      MPNowPlayingInfoPropertyPlaybackRate: playing ? 1.0 : 0.0,
    ]
    if let duration = info["duration"] as? Int,
      let elapsed = info["elapsed"] as? Int
    {
      nowPlaying[MPMediaItemPropertyPlaybackDuration] = Double(duration)
      nowPlaying[MPNowPlayingInfoPropertyElapsedPlaybackTime] = Double(elapsed)
    }
    if let artwork = artwork {
      nowPlaying[MPMediaItemPropertyArtwork] = artwork
    }
    MPNowPlayingInfoCenter.default().nowPlayingInfo = nowPlaying
    setActive(true)
  }
}

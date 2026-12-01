import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:relax_mindfulness/providers/app_state.dart';
import 'package:relax_mindfulness/providers/mixer_controller.dart';

/// Mirrors the mini-player on the iOS lock screen, Control Center and headset
/// buttons. It never owns audio: one entry represents the whole mix/session.
class NowPlayingService {
  NowPlayingService(this._app, this._mixer) : _enabled = isSupported {
    if (!_enabled) return;
    _channel.setMethodCallHandler(_handleCommand);
    _changes.addListener(_publish);
    _publish();
  }

  static const channelName = 'sanctuary/now_playing';
  static const _channel = MethodChannel(channelName);

  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  final bool _enabled;
  final AppState _app;
  final MixerController _mixer;
  late final Listenable _changes = Listenable.merge([_app, _mixer]);
  Map<String, Object?>? _lastKey;
  bool _disposed = false;

  bool get _hasAmbient =>
      _app.hasAmbientSession || _app.hasAmbientPlaybackRequest;
  bool get _hasGuided => _app.hasGuidedSession && !_hasAmbient;

  Map<String, Object?>? _snapshot() {
    if (_hasGuided) {
      return {
        'title': _app.currentGuidedTitle!,
        'subtitle': 'Sanctuary',
        'playing': _app.isGuidedPlaying,
        'duration': _app.guidedTotalSec,
        'elapsed': _app.guidedElapsedSec,
      };
    }
    if (!_hasAmbient) return null;
    final layers =
        _mixer.levels.entries.where((entry) => entry.value > 0).toList()
          ..sort((a, b) => b.value.compareTo(a.value));
    if (layers.isEmpty) return null;
    final main = layers.first.key;
    final title =
        _mixer.preset ??
        (layers.length == 1 ? main : '$main + ${layers.length - 1} more');
    // Mixes loop without an end, so there is deliberately no duration/progress.
    // A pending mix offers Pause, which cancels it just as the mini-player does.
    return {
      'title': title,
      'subtitle': 'Sanctuary',
      'playing': _mixer.canPause,
    };
  }

  void _publish() {
    if (_disposed) return;
    final snapshot = _snapshot();
    // iOS advances a playing session's clock itself. Seeks and resumes pass
    // through a non-playing state, so one-second ticks need no native update.
    final key = snapshot == null
        ? null
        : ({...snapshot}..removeWhere(
            (name, _) => name == 'elapsed' && snapshot['playing'] == true,
          ));
    if (mapEquals(key, _lastKey)) return;
    _lastKey = key;
    if (snapshot == null) {
      unawaited(_send('clear'));
    } else {
      unawaited(_send('update', snapshot));
    }
  }

  Future<void> _send(String method, [Map<String, Object?>? arguments]) async {
    try {
      await _channel.invokeMethod<void>(method, arguments);
    } on MissingPluginException {
      // Playback still works in a host without the native bridge.
    } on PlatformException catch (error) {
      debugPrint('Now Playing update failed: ${error.code}');
    }
  }

  Future<void> _handleCommand(MethodCall call) async {
    if (_disposed) return;
    switch (call.method) {
      case 'play':
        _play();
      case 'pause':
        _pause();
      case 'toggle':
        final canPause = _hasGuided
            ? _app.isGuidedPlaying || _app.isGuidedLoading
            : _mixer.canPause;
        canPause ? _pause() : _play();
      default:
        throw MissingPluginException('Unknown command ${call.method}');
    }
  }

  // Separate commands are idempotent: a late duplicate Play must never pause.
  // An ambient pause clears AppState's requests, so only MixerController can
  // resume the remembered layers at their own levels.
  void _play() {
    if (_hasGuided) {
      unawaited(_app.resumeGuidedSession());
    } else if (_hasAmbient && _mixer.selectedCount > 0 && !_mixer.canPause) {
      _mixer.togglePlayback(expandPlayer: false);
    }
  }

  void _pause() {
    if (_hasGuided) {
      if (_app.isGuidedPlaying || _app.isGuidedLoading) {
        unawaited(_app.pauseGuidedSession());
      }
    } else if (_hasAmbient && _mixer.canPause) {
      _mixer.togglePlayback(expandPlayer: false);
    }
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    if (!_enabled) return;
    _changes.removeListener(_publish);
    _channel.setMethodCallHandler(null);
    if (_lastKey != null) unawaited(_send('clear'));
  }
}

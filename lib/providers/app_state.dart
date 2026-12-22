import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:audio_session/audio_session.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:relax_mindfulness/main.dart' show localNotifications;
import 'package:relax_mindfulness/models/user_backup.dart';
import 'package:relax_mindfulness/models/bundled_recordings.dart';
import 'package:relax_mindfulness/models/vibe_sound_sets.dart';
import 'package:relax_mindfulness/models/session_soundscapes.dart';
import 'package:relax_mindfulness/services/subscription_controller.dart';

// ─── Enums ────────────────────────────────────────────────────────────────────
enum AppTab { home, meditate, breathe, sounds, sleep, aiStudio }

/// Selected/requested levels are not evidence that a player is ready to play.
enum AmbientPlaybackStatus {
  idle('Not playing'),
  loading('Loading'),
  buffering('Buffering'),
  playing('Playing'),
  paused('Paused'),
  failed('Unavailable');

  const AmbientPlaybackStatus(this.label);
  final String label;
}

enum BreathingPattern {
  box4444('Box 4-4-4-4', 4, 4, 4, 4, 'Inhale 4 · hold 4 · exhale 4 · rest 4'),
  relax478('4-7-8', 4, 7, 8, 0, 'Inhale 4 · hold 7 · exhale 8'),
  resonance55('Even 5-5', 5, 0, 5, 0, 'Inhale 5 · exhale 5 · no holds'),
  power626('Steady 6-2-6', 6, 2, 6, 2, 'Inhale 6 · hold 2 · exhale 6 · rest 2');

  const BreathingPattern(this.displayName, this.inhale, this.hold, this.exhale, this.holdOut, this.description);
  final String displayName;
  final int inhale, hold, exhale, holdOut;
  final String description;
  int get totalCycle => inhale + hold + exhale + holdOut;
}

enum BreathPhase { inhale, hold, exhale, holdOut }

enum AppWallpaper {
  rainyWindow(
    '🌧️ Rain on Glass',
    'https://images.unsplash.com/photo-1515694346937-94d85e41e6f0?auto=format&fit=crop&w=1200&q=80',
    Color(0xFF0C1924),
    Color(0xFF2DD4BF),
  ),
  cosmicAurora(
    '🌌 Cosmic Aurora',
    'https://images.unsplash.com/photo-1519681393784-d120267933ba?auto=format&fit=crop&w=1200&q=80',
    Color(0xFF0F172A),
    Color(0xFFA855F7),
  ),
  mistyForest(
    '🌲 Misty Pine Forest',
    'https://images.unsplash.com/photo-1473448912268-2022ce9509d8?auto=format&fit=crop&w=1200&q=80',
    Color(0xFF081C15),
    Color(0xFF74C69D),
  ),
  sunsetHearth(
    '🌅 Amber Sunset',
    'https://images.unsplash.com/photo-1507525428034-b723cf961d3e?auto=format&fit=crop&w=1200&q=80',
    Color(0xFF1E0E08),
    Color(0xFFE29578),
  ),
  deepOcean(
    '🌊 Deep Ocean',
    'https://images.unsplash.com/photo-1518837695005-2083093ee35b?auto=format&fit=crop&w=1200&q=80',
    Color(0xFF05131E),
    Color(0xFF38BDF8),
  ),
  pureObsidian(
    '🌑 Pure Minimal Obsidian',
    '',
    Color(0xFF030712),
    Color(0xFF64748B),
  );

  final String displayName;
  final String imageUrl;
  final Color baseColor;
  final Color accentColor;

  const AppWallpaper(this.displayName, this.imageUrl, this.baseColor, this.accentColor);
}

enum SanctuaryThemeMode {
  claymorphism('Claymorphism Soft UI', Color(0xFFF9F4EF), Color(0xFFEADBC8), isLight: true),
  neumorphism('Neumorphism Soft UI 2020', Color(0xFFE0E5EC), Color(0xFFE0E5EC), isLight: true, isNeumorphic: true),
  midnightNavy('Midnight Navy', Color(0xFF050D15), Color(0xFF0A1622)),
  forestDusk('Forest Dusk', Color(0xFF061412), Color(0xFF0D2522)),
  twilightLavender('Twilight Lavender', Color(0xFF0E0A17), Color(0xFF191228));

  const SanctuaryThemeMode(this.displayName, this.bgDark, this.bgMid, {this.isLight = false, this.isNeumorphic = false});
  final String displayName;
  final Color bgDark, bgMid;
  final bool isLight;
  final bool isNeumorphic;
}

// ─── Models ───────────────────────────────────────────────────────────────────
class SessionRecord {
  final String id, title, type;
  final int durationMinutes, moodRating;
  final DateTime timestamp;

  SessionRecord({required this.id, required this.title, required this.type,
    required this.durationMinutes, required this.timestamp, this.moodRating = 0});

  Map<String, dynamic> toJson() => {'id': id, 'title': title, 'type': type,
    'dur': durationMinutes, 'ts': timestamp.millisecondsSinceEpoch, 'mood': moodRating};

  factory SessionRecord.fromJson(Map<String, dynamic> j) => SessionRecord(
    id: j['id'] as String, title: j['title'] as String, type: j['type'] as String,
    durationMinutes: j['dur'] as int,
    timestamp: DateTime.fromMillisecondsSinceEpoch(j['ts'] as int),
    moodRating: (j['mood'] as int?) ?? 0);

  SessionRecord withMood(int m) => SessionRecord(id: id, title: title, type: type,
    durationMinutes: durationMinutes, timestamp: timestamp, moodRating: m);
}

class SoundPreset {
  final String name;
  final Map<String, double> volumes;
  SoundPreset({required this.name, required this.volumes});
  Map<String, dynamic> toJson() => {'name': name, 'volumes': volumes};
  factory SoundPreset.fromJson(Map<String, dynamic> j) => SoundPreset(
    name: j['name'] as String,
    volumes: Map<String, double>.from((j['volumes'] as Map).map((k, v) => MapEntry(k as String, (v as num).toDouble()))));
}

// ─── AppState ─────────────────────────────────────────────────────────────────
class AppState extends ChangeNotifier {
  AppState({
    AudioPlayer? guidedPlayer,
    AudioPlayer Function()? ambientPlayerFactory,
    DateTime Function()? now,
    SharedPreferences? preferences,
    SubscriptionController? subscriptions,
  }) : _prefs = preferences,
       _subscriptions = subscriptions ?? SubscriptionController(),
       _guidedPlayer = guidedPlayer ?? AudioPlayer(),
       _ambientPlayerFactory = ambientPlayerFactory ?? (() => AudioPlayer()),
       _now = now ?? DateTime.now {
    _subscriptions.addListener(_subscriptionChanged);
    _guidedStateSubscription = _guidedPlayer.playerStateStream.listen(
      (state) {
        if (_guidedDisposed || !hasGuidedSession) return;
        if (_isGuidedPlaying &&
            state.processingState == ProcessingState.completed) {
          unawaited(stopGuidedSession(completed: true));
          return;
        }
        // Follow platform interruptions and activation refusal too, not just taps.
        // A queued old event must not override the player's current intent.
        if (!_guidedReady || _isGuidedLoading) return;
        if (_isGuidedPlaying && !state.playing && !_guidedPlayer.playing) {
          _freezeGuidedClock();
          _isGuidedPlaying = false;
          notifyListeners();
        } else if (!_isGuidedPlaying &&
            state.playing &&
            _guidedPlayer.playing) {
          _startGuidedPlayback(_guidedRequest);
        }
      },
      onError: (Object error, StackTrace stack) {
        // The selected arrangement load reports its own failure; never substitute audio.
        if (!_isGuidedLoading) _failGuidedPlayback(_guidedRequest, error);
      },
    );
    _guidedPlaybackSubscription = _guidedPlayer.playbackEventStream.listen(
      (_) {},
      onError: (Object error, StackTrace stack) {
        // The selected arrangement load reports its own failure; never substitute audio.
        if (!_isGuidedLoading) _failGuidedPlayback(_guidedRequest, error);
      },
    );
  }

  SharedPreferences? _prefs;

  final AudioPlayer Function() _ambientPlayerFactory;
  final Map<String, AudioPlayer> _audioPlayers = {};
  final Set<String> _loadingTracks = {};
  final Map<String, double> _targetVolumes = {};
  final Map<String, String> _ambientErrors = {};
  final Map<AudioPlayer, StreamSubscription<PlaybackEvent>> _ambientSubscriptions = {};
  final Map<AudioPlayer, StreamSubscription<PlayerState>> _ambientStateSubscriptions = {};
  final Map<AudioPlayer, Timer> _ambientReadinessTimers = {};
  final Map<AudioPlayer, Object> _ambientPlayRequests = {};
  final Set<String> _startingTracks = {};
  double _previewDuck = 1;

  // Presentation lifetime is separate from transport intent. Pausing keeps a
  // reopenable ambient player; stopping or starting a session dismisses it.
  bool _hasAmbientSession = false;
  bool _isAmbientPlayerExpanded = false;
  bool get hasAmbientSession => _hasAmbientSession;
  bool get isAmbientPlayerExpanded =>
      _hasAmbientSession && _isAmbientPlayerExpanded;

  void showAmbientPlayer() {
    if (_guidedDisposed) return;
    _hasAmbientSession = true;
    _isAmbientPlayerExpanded = true;
    _isGuidedPlayerExpanded = false;
    notifyListeners();
  }

  void minimizeAmbientPlayer() {
    _isAmbientPlayerExpanded = false;
    if (!_guidedDisposed) notifyListeners();
  }

  String? ambientTrackError(String name) => _ambientErrors[name];

  AmbientPlaybackStatus ambientTrackStatus(String name) {
    if (_ambientErrors.containsKey(name)) return AmbientPlaybackStatus.failed;
    if ((_targetVolumes[name] ?? 0) <= 0) return AmbientPlaybackStatus.idle;
    final player = _audioPlayers[name];
    if (player == null || _loadingTracks.contains(name)) {
      return AmbientPlaybackStatus.loading;
    }
    if (player.processingState == ProcessingState.buffering ||
        player.processingState == ProcessingState.loading) {
      return AmbientPlaybackStatus.buffering;
    }
    if (player.playing && player.processingState == ProcessingState.ready) {
      return AmbientPlaybackStatus.playing;
    }
    if (_startingTracks.contains(name)) return AmbientPlaybackStatus.loading;
    return AmbientPlaybackStatus.paused;
  }

  bool isAmbientTrackLoading(String name) =>
      ambientTrackStatus(name) == AmbientPlaybackStatus.loading;
  bool isAmbientTrackPlaying(String name) =>
      ambientTrackStatus(name) == AmbientPlaybackStatus.playing;

  bool get hasAmbientPlaybackRequest => requestedAmbientTracks.isNotEmpty;
  bool get isAmbientPlaybackPending => requestedAmbientTracks.keys.any((name) {
    final status = ambientTrackStatus(name);
    return status == AmbientPlaybackStatus.loading ||
        status == AmbientPlaybackStatus.buffering;
  });

  /// Previewing never changes a saved/selected level or starts a paused mix.
  void setAmbientPreviewDucking(bool previewing) {
    if (_guidedDisposed) return;
    _previewDuck = previewing ? 0.2 : 1;
    _recalculateGainAndApply();
  }

  final AudioPlayer _guidedPlayer;
  final DateTime Function() _now;
  StreamSubscription<PlayerState>? _guidedStateSubscription;
  StreamSubscription<PlaybackEvent>? _guidedPlaybackSubscription;
  bool _guidedDisposed = false;
  int _guidedRequest = 0;
  bool _guidedReady = false;
  bool _isGuidedPlaying = false;
  bool _isGuidedLoading = false;
  bool _isGuidedPlayerExpanded = false;
  String? _guidedPlaybackError;
  String? _currentGuidedTitle;
  int _guidedRemainingSec = 0;
  int _guidedTotalSec = 0;
  int _guidedListenedMs = 0;
  DateTime? _guidedDeadline;
  DateTime? _guidedListeningStartedAt;
  Timer? _guidedTimer;

  // Master Gain Limiter & Sleep Fade Control
  double _masterGain = 1.0;
  double _fadeMaster = 1.0;
  double _ambientLevel = 1.0;

  /// The listener's own master level for every ambient layer, from 0 to 1.
  /// It scales the mix without changing each layer's saved level.
  double get ambientLevel => _ambientLevel;

  void setAmbientLevel(double value) {
    final next = value.clamp(0.0, 1.0).toDouble();
    if (next == _ambientLevel) return;
    _ambientLevel = next;
    _recalculateGainAndApply();
    notifyListeners();
  }

  // Global Sleep Auto-Fade Timer. A deadline survives delayed/background ticks;
  // the UI clock is not the source of truth for shutdown or fade gain.
  Timer? _sleepTimer;
  DateTime? _sleepDeadline;
  int? _sleepTimerTotalSec;

  int? get sleepTimerRemainingSec {
    final deadline = _sleepDeadline;
    if (deadline == null) return null;
    return ((deadline.difference(_now()).inMilliseconds + 999) ~/ 1000)
        .clamp(0, _sleepTimerTotalSec ?? 0)
        .toInt();
  }

  int? get sleepTimerTotalSec => _sleepTimerTotalSec;
  bool get isSleepTimerRunning => (sleepTimerRemainingSec ?? 0) > 0;

  bool get isGuidedPlaying => _isGuidedPlaying;
  bool get isGuidedLoading => _isGuidedLoading;
  bool get hasGuidedSession => _currentGuidedTitle != null;
  bool get isGuidedPlayerExpanded =>
      hasGuidedSession && _isGuidedPlayerExpanded;
  String? get guidedPlaybackError => _guidedPlaybackError;
  String? get currentGuidedTitle => _currentGuidedTitle;
  int get guidedTotalSec => _guidedTotalSec;
  int get guidedRemainingSec {
    final deadline = _guidedDeadline;
    if (deadline == null) return _guidedRemainingSec;
    return ((deadline.difference(_now()).inMilliseconds + 999) ~/ 1000)
        .clamp(0, _guidedTotalSec)
        .toInt();
  }

  int get guidedElapsedSec =>
      (_guidedTotalSec - guidedRemainingSec).clamp(0, _guidedTotalSec).toInt();
  bool get canSeekGuidedSession =>
      hasGuidedSession &&
      _guidedReady &&
      !_isGuidedLoading &&
      (_guidedPlayer.duration?.inMilliseconds ?? 0) > 0;

  static const Map<String, String> soundStreamUrls = {
    'Soft Rain': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/rain/light-rain.mp3',
    'Thunderstorm': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/rain/thunder.mp3',
    'Heavy Rain': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/rain/heavy-rain.mp3',
    'Rain on Window': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/rain/rain-on-window.mp3',
    'Rain on Roof': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/rain/rain-on-car-roof.mp3',
    'Rain on Umbrella': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/rain/rain-on-umbrella.mp3',
    'Rain on Tent': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/rain/rain-on-tent.mp3',
    'Rain on Leaves': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/rain/rain-on-leaves.mp3',
    'Ocean Waves': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/nature/waves.mp3',
    'Forest Birds': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/animals/birds.mp3',
    'Campfire': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/nature/campfire.mp3',
    'Wind in Trees': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/nature/wind-in-trees.mp3',
    'Howling Wind': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/nature/howling-wind.mp3',
    'Waterfall': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/nature/waterfall.mp3',
    'Frogs': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/animals/frog.mp3',
    'Jungle Day': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/nature/jungle.mp3',
    'Water Droplets': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/nature/droplets.mp3',
    'Walking in Snow': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/nature/walk-in-snow.mp3',
    'Walking on Gravel': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/nature/walk-on-gravel.mp3',
    'Walking on Leaves': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/nature/walk-on-leaves.mp3',
    'Owl Hooting': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/animals/owl.mp3',
    'Library': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/places/library.mp3',
    'Office Ambience': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/places/office.mp3',
    'Church Interior': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/places/church.mp3',
    'Temple': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/places/temple.mp3',
    'Restaurant': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/places/restaurant.mp3',
    'Crowded Bar': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/places/crowded-bar.mp3',
    'Night Village': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/places/night-village.mp3',
    'Supermarket': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/places/supermarket.mp3',
    'Airport': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/places/airport.mp3',
    'Train Ride': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/transport/train.mp3',
    'Inside a Train': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/transport/inside-a-train.mp3',
    'Airplane Cabin': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/transport/airplane.mp3',
    'Submarine': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/transport/submarine.mp3',
    'Rowing Boat': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/transport/rowing-boat.mp3',
    'Sailing Ship': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/transport/sailboat.mp3',
    'Highway Traffic': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/urban/highway.mp3',
    'Busy Street': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/urban/busy-street.mp3',
    'Clock Ticking': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/things/clock.mp3',
    'Ceiling Fan': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/things/ceiling-fan.mp3',
    'Keyboard Typing': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/things/keyboard.mp3',
    'Typewriter': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/things/typewriter.mp3',
    'Washing Machine': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/things/washing-machine.mp3',
    'Clothes Dryer': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/things/dryer.mp3',
    'Vinyl Crackle': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/things/vinyl-effect.mp3',
    'Boiling Water': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/things/boiling-water.mp3',
    'Wind Chimes': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/things/wind-chimes.mp3',
    'Windshield Wipers': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/things/windshield-wipers.mp3',
    'Steady Wind': 'https://actions.google.com/sounds/v1/weather/wind.ogg',
    'Desert Howling Wind': 'https://actions.google.com/sounds/v1/weather/desert_howling_wind.ogg',
    'Singing Bowl': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/things/singing-bowl.mp3',
    'Delta Deep Sleep': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/binaural/binaural-delta.wav',
    'Theta Meditation': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/binaural/binaural-theta.wav',
    'Alpha Focus Flow': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/binaural/binaural-alpha.wav',
    'Beta Energy': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/binaural/binaural-beta.wav',
    'Gamma Insight': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/binaural/binaural-gamma.wav',
    'Tuning Radio': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/things/tuning-radio.mp3',
    'Morse Code': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/things/morse-code.mp3',
    'Paper Rustling': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/things/paper.mp3',
    'Bubbles': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/things/bubbles.mp3',
    'Cat Purring': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/animals/cat-purring.mp3',
    'Seagulls': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/animals/seagulls.mp3',
    'Whale Song': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/animals/whale.mp3',
    'Wolf Howling': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/animals/wolf.mp3',
    'Woodpecker': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/animals/woodpecker.mp3',
    'Crows': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/animals/crows.mp3',
    'Horse Galloping': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/animals/horse-gallop.mp3',
    'Sheep Bleating': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/animals/sheep.mp3',
    'Chickens': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/animals/chickens.mp3',
    'Cows Mooing': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/animals/cows.mp3',
    'Dog Barking': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/animals/dog-barking.mp3',
    'Beehive Hum': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/animals/beehive.mp3',
    'Cosmic Drone': 'https://actions.google.com/sounds/v1/science_fiction/alien_breath.ogg',
    'Submarine Ping': 'https://actions.google.com/sounds/v1/water/submarine_ping.ogg',
    'Urban Rain': 'https://actions.google.com/sounds/v1/weather/rain_on_roof.ogg',
    'Heartbeat': 'https://actions.google.com/sounds/v1/human_voices/heartbeat.ogg',
    'Cozy Hearth': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/nature/campfire.mp3',
    'Singing Bowls': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/things/singing-bowl.mp3',
    'Temple Bowl': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/things/singing-bowl.mp3',
    // Legacy mixes may still name Ambient Piano, but a singing bowl is not a
    // piano recording. Leave that layer explicitly unconfigured until sourced.
    'Bamboo Chimes': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/things/wind-chimes.mp3',
    'Soothing Breeze': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/nature/wind-in-trees.mp3',
    'Deep Space Drone': 'https://raw.githubusercontent.com/remvze/moodist/main/public/sounds/binaural/binaural-gamma.wav',
    'Tibetan Bowls': 'https://actions.google.com/sounds/v1/musical_instruments/singing_bowl.ogg',
    'Night Forest': 'https://actions.google.com/sounds/v1/nature/night_crickets.ogg',
    'Summer Meadow': 'https://actions.google.com/sounds/v1/nature/field_insects.ogg',
    'Space Drift': 'https://actions.google.com/sounds/v1/science_fiction/space_atmosphere.ogg',
  };

  static const Map<String, String> localSoundAssets = bundledSoundAssets;

  static bool hasAmbientSource(String name) =>
      localSoundAssets.containsKey(name) || soundStreamUrls.containsKey(name);

  static String _resolveCdnUrl(String rawUrl) {
    if (rawUrl.contains('raw.githubusercontent.com/remvze/moodist/main/')) {
      return rawUrl.replaceAll(
        'https://raw.githubusercontent.com/remvze/moodist/main/',
        'https://cdn.jsdelivr.net/gh/remvze/moodist@main/',
      );
    }
    return rawUrl;
  }

  bool _isBackgroundMode = false;
  bool get isBackgroundMode => _isBackgroundMode;
  void setBackgroundMode(bool value) {
    if (_guidedDisposed || _isBackgroundMode == value) return;
    _isBackgroundMode = value;
    // Keep real audio/deadlines running without one-second UI notifications
    // while the phone is locked. Resume reconciles overdue deadlines at once.
    _scheduleGuidedTimer();
    _updateSleepTimer(notify: false);
    notifyListeners();
  }

  // ─── Manual device backup (not automatic sync or eviction prevention) ─────
  String exportUserDataToJson() {
    final data = {
      'version': UserBackupData.version,
      'exported_at': _now().toIso8601String(),
      'streak': _streak,
      'longest_streak': _longestStreak,
      'theme_mode': _themeMode.name,
      'favorites': _favorites,
      'favorite_sounds': _favoriteSounds.toList(),
      'presets': _presets.map((p) => p.toJson()).toList(),
      'renamed_presets': _renamedPresets,
      'sessions': _sessions.take(500).map((s) => s.toJson()).toList(),
      'reminder_enabled': _reminderEnabled,
      'reminder_hour': _reminderHour,
      'reminder_minute': _reminderMinute,
    };
    return const JsonEncoder.withIndent('  ').convert(data);
  }

  bool get isUserDataReady => _prefs != null;

  /// A side-effect-free review. Partial legacy backups preserve omitted fields.
  UserBackupData validateUserBackupFromJson(String source) {
    final backup = UserBackupData.parse(
      source,
      themeModes: SanctuaryThemeMode.values.map((mode) => mode.name).toSet(),
    );
    final streak = backup.values['streak'] as int? ?? _streak;
    final longest = backup.values['longest_streak'] as int? ?? _longestStreak;
    if (streak > longest) {
      throw const FormatException(
        'Longest streak cannot be shorter than streak.',
      );
    }
    return backup;
  }

  bool importUserDataFromJson(String jsonString) {
    // Do not let an early restore race the initial preference hydration.
    if (!isUserDataReady) return false;
    late final Map<String, dynamic> data;
    late final List<SoundPreset>? restoredPresets;
    late final List<SessionRecord>? restoredSessions;
    late final SanctuaryThemeMode? restoredTheme;
    try {
      data = validateUserBackupFromJson(jsonString).values;
      restoredPresets = (data['presets'] as List<Map<String, dynamic>>?)
          ?.map(SoundPreset.fromJson)
          .toList();
      restoredSessions = (data['sessions'] as List<Map<String, dynamic>>?)
          ?.map(SessionRecord.fromJson)
          .toList();
      restoredSessions?.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      final theme = data['theme_mode'] as String?;
      restoredTheme = theme == null
          ? null
          : SanctuaryThemeMode.values.firstWhere((mode) => mode.name == theme);
    } catch (_) {
      // Never log a backup body: session titles and mood history are personal.
      debugPrint('Backup validation failed; existing profile was not changed.');
      return false;
    }

    // Commit only after every field and model has been validated. In particular,
    // a bad session near the end cannot clear existing favorites or presets.
    _streak = data['streak'] as int? ?? _streak;
    _longestStreak = data['longest_streak'] as int? ?? _longestStreak;
    _themeMode = restoredTheme ?? _themeMode;
    if (data.containsKey('favorites')) {
      _favorites
        ..clear()
        ..addAll(data['favorites'] as List<String>);
    }
    if (data.containsKey('favorite_sounds')) {
      _favoriteSounds = (data['favorite_sounds'] as List<String>).toSet();
    }
    if (restoredPresets != null) _presets = restoredPresets;
    if (data.containsKey('renamed_presets')) {
      _renamedPresets = Map<String, String>.from(
        data['renamed_presets'] as Map,
      );
    }
    if (restoredSessions != null) {
      _sessions = restoredSessions;
      _totalSessions = restoredSessions.length;
      _practicedToday = _sessions.any(
        (session) => _sameDay(session.timestamp, _now()),
      );
      if (_sessions.isEmpty) {
        _prefs?.remove('last_practice_ms');
      } else {
        final latest = _sessions
            .map((session) => session.timestamp.millisecondsSinceEpoch)
            .reduce((a, b) => a > b ? a : b);
        _prefs?.setInt('last_practice_ms', latest);
      }
    }
    _reminderEnabled = data['reminder_enabled'] as bool? ?? _reminderEnabled;
    _reminderHour = data['reminder_hour'] as int? ?? _reminderHour;
    _reminderMinute = data['reminder_minute'] as int? ?? _reminderMinute;
    // A partial backup must not rewrite unrelated preference categories either.
    if (data.containsKey('favorites')) _saveFavorites();
    if (restoredPresets != null) _savePresets();
    if (restoredSessions != null) _saveSessions();
    if (data.containsKey('favorite_sounds')) {
      _prefs?.setStringList('favorite_sounds', _favoriteSounds.toList());
    }
    if (data.containsKey('renamed_presets')) {
      _prefs?.setString('renamed_presets', jsonEncode(_renamedPresets));
    }
    if (data.containsKey('streak')) _prefs?.setInt('streak', _streak);
    if (data.containsKey('longest_streak')) {
      _prefs?.setInt('longest_streak', _longestStreak);
    }
    if (data.containsKey('theme_mode')) {
      _prefs?.setString('theme_mode', _themeMode.name);
    }
    if (data.containsKey('reminder_enabled')) {
      _prefs?.setBool('reminder_enabled', _reminderEnabled);
    }
    if (data.containsKey('reminder_hour')) {
      _prefs?.setInt('reminder_hour', _reminderHour);
    }
    if (data.containsKey('reminder_minute')) {
      _prefs?.setInt('reminder_minute', _reminderMinute);
    }
    notifyListeners();
    return true;
  }

  SanctuaryThemeMode _themeMode = SanctuaryThemeMode.midnightNavy;
  SanctuaryThemeMode get themeMode => _themeMode;
  void setThemeMode(SanctuaryThemeMode mode) {
    _themeMode = mode;
    _prefs?.setString('theme_mode', mode.name);
    notifyListeners();
  }

  AppWallpaper _wallpaper = AppWallpaper.rainyWindow;
  AppWallpaper get wallpaper => _wallpaper;
  void setWallpaper(AppWallpaper w) {
    _wallpaper = w;
    _prefs?.setInt('app_wallpaper', w.index);
    notifyListeners();
  }

  bool get isAnyAudioPlaying => _isGuidedPlaying || activeAmbientTracks.isNotEmpty;
  bool get isPlayingAny => isAnyAudioPlaying;

  /// Intent is retained through loading, buffering and platform interruptions.
  /// Use this for cancellation/selection, never for a playing count or glow.
  Map<String, double> get requestedAmbientTracks =>
      Map.fromEntries(_targetVolumes.entries.where((e) => e.value > 0));

  /// The owned player must report both playing and ready. This is native
  /// readiness evidence, not a guarantee about the device's speaker output.
  Map<String, double> get activeAmbientTracks => Map.fromEntries(
    _targetVolumes.entries.where((e) => isAmbientTrackPlaying(e.key)),
  );

  String get activePlayingLabel {
    if (_isGuidedPlaying && _currentGuidedTitle != null) {
      return _currentGuidedTitle!;
    }
    final activeTracks = activeAmbientTracks.keys.toList();
    if (activeTracks.isEmpty) return 'No Audio Playing';
    if (activeTracks.length == 1) return activeTracks.first;
    return '${activeTracks.first} + ${activeTracks.length - 1} more';
  }

  // Store access is never loaded from the legacy is_premium/trial_* flags.
  // AppState owns this controller, including when injected for tests.
  final SubscriptionController _subscriptions;
  SubscriptionController get subscriptions => _subscriptions;
  int _totalSessions = 0;

  bool get isPremium => _subscriptions.hasFullAccess;
  bool get trialActive => _subscriptions.trialActive;
  int get trialDaysLeft => _subscriptions.trialDaysLeft;
  bool get hasFullAccess => _subscriptions.hasFullAccess;

  Future<void> initializePurchases() => _subscriptions.initialize();
  Future<void> refreshPurchaseStatus() => _subscriptions.refresh();
  Future<BillingResult> restorePurchase() => _subscriptions.restore();

  void _subscriptionChanged() {
    if (!_guidedDisposed) notifyListeners();
  }

  bool _onboardingDone = true;
  bool get onboardingDone => _onboardingDone;
  void completeOnboarding() {
    _onboardingDone = true;
    _prefs?.setBool('onboarding_done', true);
    notifyListeners();
  }

  int _streak = 0;
  int _longestStreak = 0;
  bool _practicedToday = false;
  int get streak => _streak;
  int get longestStreak => _longestStreak;
  bool get practicedToday => _practicedToday;

  List<SessionRecord> _sessions = [];
  List<SessionRecord> get sessions => List.unmodifiable(_sessions);

  int get totalMinutes => _sessions.fold(0, (sum, s) => sum + s.durationMinutes);

  double get avgMood {
    final rated = _sessions.where((s) => s.moodRating > 0);
    if (rated.isEmpty) return 0.0;
    final total = rated.fold(0, (sum, s) => sum + s.moodRating);
    return total / rated.length;
  }

  List<MapEntry<String, int>> get weeklyMinutes {
    final days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final now = _now();
    // Calendar dates, not 24-hour offsets: a daylight-saving transition must
    // not shift Monday's activity onto the neighboring day.
    final mondayDay = now.day - (now.weekday - 1);

    return days.asMap().entries.map((e) {
      final dayDate = DateTime(now.year, now.month, mondayDay + e.key);
      final dayMins = _sessions
          .where((s) => _sameDay(s.timestamp, dayDate))
          .fold(0, (sum, s) => sum + s.durationMinutes);
      return MapEntry(e.value, dayMins);
    }).toList();
  }

  Map<String, int> get categoryBreakdown {
    final map = <String, int>{};
    for (final s in _sessions) {
      map[s.type] = (map[s.type] ?? 0) + s.durationMinutes;
    }
    return map;
  }

  AppTab _tab = AppTab.home;
  AppTab get tab => _tab;
  void setTab(AppTab t) { _tab = t; notifyListeners(); }

  String _selectedMoodFilter = 'Calm';
  String get selectedMoodFilter => _selectedMoodFilter;

  void setMoodFilter(String mood) {
    _selectedMoodFilter = mood;
    notifyListeners();
  }

  Map<String, String> _renamedPresets = {};
  Map<String, String> get renamedPresets => Map.unmodifiable(_renamedPresets);

  Set<String> _favoriteSounds = {'Soft Rain', 'Ocean Waves', 'Campfire'};
  Set<String> get favoriteSounds => Set.unmodifiable(_favoriteSounds);

  bool isFavorite(String name) => _favoriteSounds.contains(name);

  void toggleFavoriteSound(String name) {
    if (_favoriteSounds.contains(name)) {
      _favoriteSounds.remove(name);
    } else {
      _favoriteSounds.add(name);
    }
    _prefs?.setStringList('favorite_sounds', _favoriteSounds.toList());
    notifyListeners();
  }

  void renameCuratedPreset(String oldName, String newName) {
    _renamedPresets[oldName] = newName;
    _prefs?.setString('renamed_presets', jsonEncode(_renamedPresets));
    notifyListeners();
  }

  String getPresetDisplayName(String originalName) {
    return _renamedPresets[originalName] ?? originalName;
  }

  // New bundled-source sets lead the tray; the eight familiar names/recipes stay
  // addressable for existing bookmarks, renames and saved mix workflows.
  static final Map<String, Map<String, double>> curatedPresets =
      Map<String, Map<String, double>>.unmodifiable({
        for (final soundSet in vibeSoundSets) soundSet.name: soundSet.levels,
        ...const <String, Map<String, double>>{
          '🌧️ Rainy Cabin': {
            'Soft Rain': 0.70,
            'Cozy Hearth': 0.35,
            'Ambient Piano': 0.20,
          },
          '🌊 Beach Sunset': {
            'Ocean Waves': 0.70,
            'Soothing Breeze': 0.40,
            'Bamboo Chimes': 0.20,
          },
          '🌌 Deep Space': {'Deep Space Drone': 0.70, 'Singing Bowls': 0.30},
          '🌲 Forest Walk': {
            'Mountain Stream': 0.60,
            'Forest Birds': 0.40,
            'Soothing Breeze': 0.30,
          },
          '⚡ Thunderstorm': {
            'Thunderstorm': 0.70,
            'Soft Rain': 0.50,
            'Soothing Breeze': 0.20,
          },
          '🧘 Zen Sanctuary': {
            'Singing Bowls': 0.60,
            'Bamboo Chimes': 0.40,
            'Mountain Stream': 0.30,
          },
          '🔥 Campfire Night': {'Cozy Hearth': 0.75, 'Soothing Breeze': 0.30},
          '🕊️ Peace Flow': {
            'Ambient Piano': 0.65,
            'Soft Rain': 0.30,
            'Singing Bowls': 0.25,
          },
        },
      });

  Future<void> applyCuratedPreset(String presetName) async {
    if (_guidedDisposed) return;
    final volumes = curatedPresets[presetName];
    if (volumes == null) return;
    showAmbientPlayer();
    // Preset links must include local-only recordings, not just URL-map keys.
    // Set intent concurrently so one pending source cannot serialize the mix.
    final names = {...requestedAmbientTracks.keys, ...volumes.keys};
    await Future.wait([
      for (final name in names)
        updateSoundTrackVolume(name, volumes[name] ?? 0),
    ]);
  }

  Future<void> pauseAllAmbientSoundTracks() async {
    final entries = _audioPlayers.entries.toList();
    final pending = {
      for (final entry in entries)
        if (_loadingTracks.contains(entry.key) ||
            _startingTracks.contains(entry.key) ||
            ambientTrackStatus(entry.key) == AmbientPlaybackStatus.buffering)
          entry.key,
    };
    _targetVolumes.clear();
    final operations = <Future<void>>[];
    for (final entry in entries) {
      if (pending.contains(entry.key)) {
        // Revoke ownership synchronously, before a new request can reuse a
        // cancelled load/start. Its late events cannot affect the new player.
        _audioPlayers.remove(entry.key);
        _loadingTracks.remove(entry.key);
        _startingTracks.remove(entry.key);
        operations.add(_releaseAmbient(entry.value));
      } else {
        operations.add(_silenceAmbientIfUnwanted(entry.key, entry.value));
      }
    }
    _recalculateGainAndApply();
    if (!_guidedDisposed) notifyListeners();
    await Future.wait(operations);
  }

  // Timed, per-session ambient arrangements, never narration. Loading never consumes the
  // session timer; pausing retains both the session and the source position.
  Future<void> playGuidedSession(String title, int durationMins) async {
    if (durationMins <= 0 || _guidedDisposed) return;
    if (_currentGuidedTitle == title && guidedRemainingSec > 0) {
      showGuidedPlayer();
      await resumeGuidedSession();
      return;
    }

    final request = ++_guidedRequest;
    _hasAmbientSession = false;
    _isAmbientPlayerExpanded = false;
    _freezeGuidedClock();
    _currentGuidedTitle = title;
    _guidedTotalSec = durationMins * 60;
    _guidedRemainingSec = _guidedTotalSec;
    _guidedListenedMs = 0;
    _guidedReady = false;
    _isGuidedPlaying = false;
    _isGuidedLoading = true;
    _isGuidedPlayerExpanded = true;
    _guidedPlaybackError = null;
    notifyListeners();

    try {
      await _guidedPlayer.stop();
      if (!_isCurrentGuidedRequest(request)) return;
      await pauseAllAmbientSoundTracks();
      if (!_isCurrentGuidedRequest(request)) return;
      await _loadGuidedAudio(request);
      if (!_isCurrentGuidedRequest(request)) return;
      _startGuidedPlayback(request);
    } catch (error) {
      _failGuidedPlayback(request, error);
    }
  }

  bool _isGuidedLooping = true;
  bool get isGuidedLooping => _isGuidedLooping;

  bool _isCurrentGuidedRequest(int request) =>
      !_guidedDisposed && request == _guidedRequest && hasGuidedSession;

  Future<void> _loadGuidedAudio(int request) async {
    final soundscape = sessionSoundscapeForTitle(_currentGuidedTitle);
    if (soundscape == null) {
      throw StateError('No ambient arrangement is configured for this session.');
    }
    if (!_isCurrentGuidedRequest(request)) return;
    // A card has one explicit, local arrangement. A missing/corrupt asset must
    // not silently become the old shared sample or an unrelated remote stream.
    await _guidedPlayer.setAsset(soundscape.assetPath);
    if (!_isCurrentGuidedRequest(request)) return;
    await _guidedPlayer.setLoopMode(
      _isGuidedLooping ? LoopMode.one : LoopMode.off,
    );
    if (!_isCurrentGuidedRequest(request)) return;
    await _guidedPlayer.setVolume(0.35);
    if (!_isCurrentGuidedRequest(request)) return;
    _guidedReady = true;
    // A retry preserves elapsed session time rather than silently starting over.
    if (guidedElapsedSec > 0) await _seekGuidedAudio(guidedElapsedSec);
  }

  void _startGuidedPlayback(int request) {
    if (!_isCurrentGuidedRequest(request)) return;
    _isGuidedLoading = false;
    _guidedPlaybackError = null;
    _isGuidedPlaying = true;
    final now = _now();
    _guidedDeadline = now.add(Duration(seconds: _guidedRemainingSec));
    _guidedListeningStartedAt = now;
    _scheduleGuidedTimer();
    if (!_isCurrentGuidedRequest(request) || !_isGuidedPlaying) return;
    notifyListeners();
    // just_audio's play future finishes when playback stops, not when it starts.
    unawaited(
      _guidedPlayer.play().catchError((Object error) {
        _failGuidedPlayback(request, error);
      }),
    );
  }

  void _scheduleGuidedTimer() {
    _guidedTimer?.cancel();
    _guidedTimer = null;
    final request = _guidedRequest;
    final deadline = _guidedDeadline;
    if (!_isCurrentGuidedRequest(request) ||
        !_isGuidedPlaying ||
        deadline == null)
      return;
    final remaining = deadline.difference(_now());
    if (remaining <= Duration.zero) {
      unawaited(stopGuidedSession(completed: true));
    } else if (_isBackgroundMode) {
      // One wake at the deadline, not a UI heartbeat throughout a long session.
      _guidedTimer = Timer(remaining, () {
        if (_isCurrentGuidedRequest(request) && _isGuidedPlaying) {
          _scheduleGuidedTimer();
        }
      });
    } else {
      _guidedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!_isCurrentGuidedRequest(request) || !_isGuidedPlaying) return;
        if (guidedRemainingSec <= 0) {
          unawaited(stopGuidedSession(completed: true));
        } else {
          notifyListeners();
        }
      });
    }
  }

  void _freezeGuidedClock() {
    final remaining = guidedRemainingSec;
    final started = _guidedListeningStartedAt;
    if (started != null) {
      // Do not count time beyond an expired deadline when a background timer is late.
      final deadline = _guidedDeadline;
      final now = _now();
      final end = deadline != null && now.isAfter(deadline) ? deadline : now;
      final listened = end.difference(started).inMilliseconds;
      if (listened > 0) _guidedListenedMs += listened;
    }
    _guidedRemainingSec = remaining;
    _guidedDeadline = null;
    _guidedListeningStartedAt = null;
    _guidedTimer?.cancel();
    _guidedTimer = null;
  }

  void _failGuidedPlayback(int request, Object error) {
    if (!_isCurrentGuidedRequest(request)) return;
    ++_guidedRequest;
    _freezeGuidedClock();
    _isGuidedPlaying = false;
    _isGuidedLoading = false;
    _guidedReady = false;
    _guidedPlaybackError =
        'This session’s soundscape is unavailable. Try again.';
    debugPrint('Guided playback error: $error');
    unawaited(
      _guidedPlayer.pause().catchError((Object pauseError) {
        debugPrint('Could not pause failed guided audio: $pauseError');
      }),
    );
    notifyListeners();
  }

  void showGuidedPlayer() {
    if (!hasGuidedSession) return;
    _hasAmbientSession = false;
    _isAmbientPlayerExpanded = false;
    _isGuidedPlayerExpanded = true;
    notifyListeners();
  }

  void minimizeGuidedPlayer() {
    _isGuidedPlayerExpanded = false;
    notifyListeners();
  }

  Future<void> resumeGuidedSession() async {
    if (!hasGuidedSession ||
        _isGuidedPlaying ||
        _isGuidedLoading ||
        _guidedDisposed)
      return;
    if (_guidedRemainingSec <= 0) return;
    _hasAmbientSession = false;
    _isAmbientPlayerExpanded = false;
    final request = ++_guidedRequest;
    _isGuidedLoading = true;
    _guidedPlaybackError = null;
    notifyListeners();
    try {
      await pauseAllAmbientSoundTracks();
      if (!_isCurrentGuidedRequest(request)) return;
      if (!_guidedReady) await _loadGuidedAudio(request);
      if (!_isCurrentGuidedRequest(request)) return;
      await _guidedPlayer.setLoopMode(
        _isGuidedLooping ? LoopMode.one : LoopMode.off,
      );
      if (!_isCurrentGuidedRequest(request)) return;
      _startGuidedPlayback(request);
    } catch (error) {
      _failGuidedPlayback(request, error);
    }
  }

  Future<void> pauseGuidedSession() async {
    if (!hasGuidedSession) return;
    ++_guidedRequest; // Prevent an in-flight load or play failure from reviving audio.
    _freezeGuidedClock();
    _isGuidedPlaying = false;
    _isGuidedLoading = false;
    notifyListeners();
    try {
      await _guidedPlayer.pause();
    } catch (error) {
      debugPrint('Could not pause guided audio: $error');
    }
  }

  void extendGuidedSession(int extraMins) {
    if (!hasGuidedSession || extraMins <= 0) return;
    final extra = extraMins * 60;
    _guidedRemainingSec = guidedRemainingSec + extra;
    _guidedTotalSec += extra;
    if (_guidedDeadline != null) {
      _guidedDeadline = _guidedDeadline!.add(Duration(seconds: extra));
      _scheduleGuidedTimer();
    }
    notifyListeners();
  }

  Future<void> toggleGuidedLoop() async {
    if (!hasGuidedSession || _isGuidedLoading) return;
    final request = _guidedRequest;
    _isGuidedLooping = !_isGuidedLooping;
    notifyListeners();
    try {
      await _guidedPlayer.setLoopMode(
        _isGuidedLooping ? LoopMode.one : LoopMode.off,
      );
    } catch (error) {
      _failGuidedPlayback(request, error);
    }
  }

  Future<void> _seekGuidedAudio(int elapsedSeconds) async {
    final duration = _guidedPlayer.duration?.inMilliseconds ?? 0;
    final milliseconds = elapsedSeconds * 1000;
    final position = duration <= 0
        ? milliseconds
        : _isGuidedLooping
        ? milliseconds % duration
        : milliseconds.clamp(0, duration - 1).toInt();
    await _guidedPlayer.seek(Duration(milliseconds: position));
  }

  Future<void> seekGuidedSession(int elapsedSeconds) async {
    if (!canSeekGuidedSession) return;
    final wasPlaying = _isGuidedPlaying;
    final request = ++_guidedRequest;
    _freezeGuidedClock();
    _isGuidedPlaying = false;
    _isGuidedLoading = true;
    // Seeking does not count skipped time as listening or complete a session.
    final elapsed = elapsedSeconds.clamp(0, _guidedTotalSec - 1).toInt();
    _guidedRemainingSec = _guidedTotalSec - elapsed;
    notifyListeners();
    try {
      await _guidedPlayer.pause();
      if (!_isCurrentGuidedRequest(request)) return;
      await _seekGuidedAudio(elapsed);
      if (!_isCurrentGuidedRequest(request)) return;
      _isGuidedLoading = false;
      if (wasPlaying) {
        _startGuidedPlayback(request);
      } else {
        notifyListeners();
      }
    } catch (error) {
      _failGuidedPlayback(request, error);
    }
  }

  Future<void> restartGuidedSession() async {
    // Restart the actual selected (and possibly extended) duration, never 10 min.
    await seekGuidedSession(0);
  }

  Future<void> stopGuidedSession({bool completed = false}) async {
    final title = _currentGuidedTitle;
    ++_guidedRequest;
    _freezeGuidedClock();
    final listenedMinutes = _guidedListenedMs ~/ Duration.millisecondsPerMinute;
    _isGuidedPlaying = false;
    _isGuidedLoading = false;
    _isGuidedPlayerExpanded = false;
    _guidedReady = false;
    _guidedPlaybackError = null;
    _currentGuidedTitle = null;
    _guidedRemainingSec = 0;
    _guidedTotalSec = 0;
    _guidedListenedMs = 0;
    if (!_guidedDisposed) notifyListeners();
    try {
      await _guidedPlayer.stop();
    } catch (error) {
      debugPrint('Could not stop guided audio: $error');
    }
    // Do not manufacture a ten-minute completion or count skipped/paused time.
    if (!_guidedDisposed && completed && title != null && listenedMinutes > 0) {
      recordSession(title, 'Meditation', listenedMinutes);
    }
  }

  double getTrackVolume(String name) => _targetVolumes[name] ?? 0.0;

  void _recalculateGainAndApply() {
    final activeVolumes = _targetVolumes.values.where((v) => v > 0).toList();
    final sum = activeVolumes.fold<double>(0.0, (a, b) => a + b);
    // Soft master limiter: clamp combined multi-track headroom to 1.0 to eliminate clipping
    _masterGain = sum > 1.0 ? (1.0 / sum) : 1.0;

    for (final entry in _audioPlayers.entries) {
      final name = entry.key;
      final player = entry.value;
      final target = _targetVolumes[name] ?? 0.0;
      if (target > 0) {
        // Soft per-track cap (0.85 max) + master limiter + sleep fade master
        final effective = (target * _masterGain * _ambientLevel * _fadeMaster * _previewDuck).clamp(0.0, 0.85);
        unawaited(player.setVolume(effective).catchError((Object error) {}));
      } else {
        unawaited(player.setVolume(0.0).catchError((Object error) {}));
      }
    }
  }

  Future<void> _evictColdPlayers() async {
    if (_audioPlayers.length <= 12) return;
    final coldKeys = _audioPlayers.keys
        .where((key) => (_targetVolumes[key] ?? 0.0) <= 0.0)
        .take(_audioPlayers.length - 12)
        .toList();
    for (final key in coldKeys) {
      // Another user action may have resumed this track while a previous
      // eviction was awaiting disposal. Never evict a newly active layer.
      if ((_targetVolumes[key] ?? 0) > 0) continue;
      _loadingTracks.remove(key);
      _startingTracks.remove(key);
      final player = _audioPlayers.remove(key);
      if (player != null) await _releaseAmbient(player);
    }
  }

  bool _ownsAmbient(String name, AudioPlayer player) =>
      !_guidedDisposed && identical(_audioPlayers[name], player);

  bool _wantsAmbient(String name, AudioPlayer player) =>
      _ownsAmbient(name, player) && (_targetVolumes[name] ?? 0) > 0;

  Future<void> _releaseAmbient(AudioPlayer player) async {
    _ambientReadinessTimers.remove(player)?.cancel();
    _ambientPlayRequests.remove(player);
    // Queue silence before awaiting stream cancellation/disposal: an old
    // activation may still complete while this no-longer-owned player closes.
    try {
      unawaited(player.setVolume(0).catchError((Object error) {}));
    } catch (_) {}
    try {
      await _ambientStateSubscriptions.remove(player)?.cancel();
    } catch (_) {}
    try {
      await _ambientSubscriptions.remove(player)?.cancel();
    } catch (_) {}
    try {
      await player.dispose();
    } catch (_) {}
  }

  Future<void> _silenceAmbientIfUnwanted(String name, AudioPlayer player) async {
    if (!_ownsAmbient(name, player) || _wantsAmbient(name, player)) return;
    _ambientPlayRequests.remove(player);
    _ambientReadinessTimers.remove(player)?.cancel();
    _startingTracks.remove(name);
    try {
      await player.setVolume(0);
      if (!_ownsAmbient(name, player)) return;
      if (!_wantsAmbient(name, player)) await player.pause();
      if (_wantsAmbient(name, player)) {
        // A new request may have arrived while the mute/pause was in flight.
        // The completed pause can end that newer play future as well; restart
        // it with a fresh token rather than leaving a stale pending-start flag.
        if (!player.playing) _startingTracks.remove(name);
        _recalculateGainAndApply();
        _startAmbient(name, player);
      }
    } catch (_) {}
  }

  void _onAmbientStateChanged(String name, AudioPlayer player) {
    if (!_ownsAmbient(name, player) || _loadingTracks.contains(name)) return;
    // Read the current player rather than trusting a queued old stream event.
    if (_wantsAmbient(name, player) &&
        player.processingState == ProcessingState.completed) {
      // Ambient sources loop. An unexpected end must be retryable, not an
      // apparently paused layer whose player still has playing intent set.
      unawaited(_failAmbient(name, player));
      return;
    }
    if (isAmbientTrackPlaying(name)) {
      _startingTracks.remove(name);
      _ambientReadinessTimers.remove(player)?.cancel();
    } else if (!_wantsAmbient(name, player) && player.playing) {
      unawaited(_silenceAmbientIfUnwanted(name, player));
    }
    notifyListeners();
  }

  Future<void> _failAmbient(String name, AudioPlayer player) async {
    if (!_ownsAmbient(name, player)) return;
    _audioPlayers.remove(name);
    _loadingTracks.remove(name);
    _startingTracks.remove(name);
    _targetVolumes.remove(name);
    _ambientErrors[name] = 'This recording could not play. Try again or replace this sound.';
    _recalculateGainAndApply();
    notifyListeners();
    await _releaseAmbient(player);
  }

  void _startAmbient(String name, AudioPlayer player) {
    if (!_wantsAmbient(name, player) || player.playing ||
        _startingTracks.contains(name)) return;
    final request = Object();
    _ambientPlayRequests[player] = request;
    _startingTracks.add(name);
    _ambientReadinessTimers.remove(player)?.cancel();
    _ambientReadinessTimers[player] = Timer(const Duration(seconds: 12), () {
      if (!_wantsAmbient(name, player) ||
          !identical(_ambientPlayRequests[player], request)) return;
      if (!isAmbientTrackPlaying(name)) {
        unawaited(_failAmbient(name, player));
      } else {
        _onAmbientStateChanged(name, player);
      }
    });
    try {
      // A loop's play future ends at pause/stop, not when playback starts.
      // Readiness comes only from the player's current ready/playing state.
      unawaited(player.play().then((_) {
        if (!_ownsAmbient(name, player) ||
            !identical(_ambientPlayRequests[player], request)) return;
        _startingTracks.remove(name);
        _ambientReadinessTimers.remove(player)?.cancel();
        _onAmbientStateChanged(name, player);
      }, onError: (Object error, StackTrace stack) {
        if (_wantsAmbient(name, player) &&
            identical(_ambientPlayRequests[player], request)) {
          unawaited(_failAmbient(name, player));
        }
      }));
      _onAmbientStateChanged(name, player);
    } catch (_) {
      unawaited(_failAmbient(name, player));
    }
  }

  /// Updates mixer intent/gain. Gain-only edits to retained players pass
  /// [resumePaused] false so native interruptions need an explicit Play action.
  /// New/pending loads still follow their existing request and readiness fences.
  /// Mixer layer edits pass [expandPlayer] false: a sound switch or volume
  /// gesture keeps the current page and exposes the mini-player instead.
  Future<void> updateSoundTrackVolume(
    String name,
    double volume, {
    bool resumePaused = true,
    bool expandPlayer = true,
  }) async {
    if (_guidedDisposed || !volume.isFinite) return;
    final effectiveVolume = volume.clamp(0.0, 1.0).toDouble();
    if (effectiveVolume <= 0) {
      final pending = _loadingTracks.contains(name) ||
          _startingTracks.contains(name) ||
          ambientTrackStatus(name) == AmbientPlaybackStatus.buffering;
      _targetVolumes[name] = 0;
      final player = _audioPlayers[name];
      Future<void>? stopping;
      if (player != null) {
        if (pending) {
          // Remove ownership before disposal: a late load cannot start playback.
          _audioPlayers.remove(name);
          _loadingTracks.remove(name);
          _startingTracks.remove(name);
          stopping = _releaseAmbient(player);
        } else {
          stopping = _silenceAmbientIfUnwanted(name, player);
        }
      }
      _recalculateGainAndApply();
      notifyListeners();
      await stopping;
      if (_guidedDisposed) return;
      unawaited(_evictColdPlayers());
      return;
    }

    final localAsset = localSoundAssets[name];
    final url = soundStreamUrls[name];
    if (localAsset == null && url == null) {
      // Never substitute unrelated heavy rain for a missing catalog recording.
      _targetVolumes.remove(name);
      _ambientErrors[name] = 'No recording is configured for this sound. Choose a bundled replacement.';
      notifyListeners();
      return;
    }
    _ambientErrors.remove(name);
    _targetVolumes[name] = effectiveVolume;
    // Keep a reopenable mini-player even for the first inline sound switch.
    // Direct legacy starts keep their existing opt-in/default expansion, while
    // later volume/loading events never undo an intentional minimize.
    if (!_hasAmbientSession) {
      _hasAmbientSession = true;
      _isAmbientPlayerExpanded = expandPlayer;
    }
    _isGuidedPlayerExpanded = false;
    if (_isGuidedPlaying || _isGuidedLoading) await pauseGuidedSession();
    if (_guidedDisposed || (_targetVolumes[name] ?? 0) <= 0) return;
    final existing = _audioPlayers[name];
    if (existing != null) {
      _recalculateGainAndApply();
      // Gain-only updates preserve a native/platform pause, while an original
      // in-flight load still owns its eventual start. Play/Retry opt into resume.
      if (resumePaused && !_loadingTracks.contains(name)) {
        _startAmbient(name, existing);
      }
      notifyListeners();
      return;
    }

    late final AudioPlayer player;
    try {
      player = _ambientPlayerFactory();
    } catch (_) {
      _targetVolumes.remove(name);
      _ambientErrors[name] = 'This recording could not play. Try again or replace this sound.';
      notifyListeners();
      return;
    }
    _audioPlayers[name] = player;
    _loadingTracks.add(name);
    _ambientSubscriptions[player] = player.playbackEventStream.listen(
      (_) {},
      onError: (Object error, StackTrace stack) {
        if (!_loadingTracks.contains(name)) unawaited(_failAmbient(name, player));
      },
    );
    _ambientStateSubscriptions[player] = player.playerStateStream.listen(
      (_) => _onAmbientStateChanged(name, player),
      onError: (Object error, StackTrace stack) {
        if (!_loadingTracks.contains(name)) unawaited(_failAmbient(name, player));
      },
    );
    _recalculateGainAndApply();
    notifyListeners();
    // A bundled recording has one fixed local identity. A matching display name
    // does not prove the legacy network file is the same recording or cleared
    // for redistribution. Retry the bundled asset; never silently switch it.
    // Stream-only legacy selections remain explicit CDN/raw transport attempts.
    final sources = <String>[
      if (localAsset != null)
        localAsset
      else if (url != null) ...[
        _resolveCdnUrl(url),
        if (_resolveCdnUrl(url) != url) url,
      ],
    ];
    var loaded = false;
    for (final source in sources) {
      if (!_wantsAmbient(name, player)) break;
      try {
        if (source.startsWith('assets/')) {
          await player.setAsset(source).timeout(const Duration(seconds: 12));
        } else {
          await player.setUrl(source).timeout(const Duration(seconds: 12));
        }
        if (!_wantsAmbient(name, player)) break;
        await player.setLoopMode(LoopMode.one);
        loaded = true;
        break;
      } catch (_) {
        // A bundled failure must not try a different recording. Stream-only
        // CDN/raw attempts use the same configured URL. Keep payloads private.
      }
    }
    if (!_ownsAmbient(name, player)) return;
    _loadingTracks.remove(name);
    if (!_wantsAmbient(name, player)) {
      _audioPlayers.remove(name);
      await _releaseAmbient(player);
      if (!_guidedDisposed) notifyListeners();
      return;
    }
    if (!loaded) {
      await _failAmbient(name, player);
      return;
    }
    _recalculateGainAndApply();
    _startAmbient(name, player);
    notifyListeners();
  }

  Future<void> stopAllAudio() async {
    _hasAmbientSession = false;
    _isAmbientPlayerExpanded = false;
    // Both operations revoke intent before their first await. A late global
    // stop must not pause a newer ambient request that now owns playback.
    await Future.wait([
      pauseAllAmbientSoundTracks(),
      stopGuidedSession(completed: false),
    ]);
  }

  // ─── Global Sleep Auto-Fade Timer ───────────────────────────────────────────
  void startSleepTimer(int minutes) {
    if (_guidedDisposed || minutes <= 0) return;
    _sleepTimer?.cancel();
    final total = minutes * 60;
    _sleepTimerTotalSec = total;
    _sleepDeadline = _now().add(Duration(seconds: total));
    _fadeMaster = 1.0;
    _recalculateGainAndApply();
    _scheduleSleepTimer();
    notifyListeners();
  }

  void _scheduleSleepTimer() {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    final deadline = _sleepDeadline;
    if (_guidedDisposed || deadline == null) return;
    final remaining = deadline.difference(_now());
    final Duration delay;
    if (remaining <= Duration.zero) {
      delay = Duration.zero;
    } else if (_isBackgroundMode && remaining > const Duration(seconds: 30)) {
      // Outside the final fade there is no volume work or visible countdown.
      delay = remaining - const Duration(seconds: 30);
    } else {
      delay = remaining < const Duration(seconds: 1)
          ? remaining
          : const Duration(seconds: 1);
    }
    _sleepTimer = Timer(delay, () => _updateSleepTimer());
  }

  void _updateSleepTimer({bool notify = true}) {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    final deadline = _sleepDeadline;
    if (_guidedDisposed || deadline == null) return;
    final remaining = deadline.difference(_now()).inMilliseconds;
    if (remaining <= 0) {
      _sleepDeadline = null;
      _sleepTimerTotalSec = null;
      _fadeMaster = 1.0;
      // Clear ownership before asynchronous shutdown: a cancelled/replaced
      // timer cannot later mutate a new countdown or revive a pending source.
      // A shutdown deadline is never proof of listening or a completed session.
      unawaited(stopAllAudio());
      return;
    }
    final fade = (remaining / 30000.0).clamp(0.0, 1.0).toDouble();
    if (_fadeMaster != fade) {
      _fadeMaster = fade;
      _recalculateGainAndApply();
    }
    _scheduleSleepTimer();
    if (notify && !_isBackgroundMode) notifyListeners();
  }

  void cancelSleepTimer() {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _sleepDeadline = null;
    _sleepTimerTotalSec = null;
    _fadeMaster = 1.0;
    _recalculateGainAndApply();
    notifyListeners();
  }

  // ─── Mix Share & Deep Linking ───────────────────────────────────────────────
  String generateShareUrl() {
    final active = _targetVolumes.entries.where((e) => e.value > 0).toList();
    if (active.isEmpty) return 'https://sanctuary.app/allinone/';
    final pairs = active.map((e) => '${Uri.encodeComponent(e.key)}:${(e.value * 100).round()}').join(',');
    return 'https://sanctuary.app/allinone/?mix=$pairs';
  }

  void parseAndApplyMixFromUri(Uri uri) {
    try {
      final mixParam = uri.queryParameters['mix'];
      if (mixParam != null && mixParam.isNotEmpty) {
        final parts = mixParam.split(',');
        for (final part in parts) {
          final kv = part.split(':');
          if (kv.length == 2) {
            final name = Uri.decodeComponent(kv[0]);
            final vol = (double.tryParse(kv[1]) ?? 50) / 100.0;
            if (hasAmbientSource(name)) {
              updateSoundTrackVolume(name, vol);
            }
          }
        }
        return;
      }
      final presetParam = uri.queryParameters['preset'];
      if (presetParam != null && curatedPresets.containsKey(presetParam)) {
        applyCuratedPreset(presetParam);
      }
    } catch (e) {
      debugPrint('Error parsing mix from URL: $e');
    }
  }

  bool _showMoodDialog = false;
  bool get showMoodDialog => _showMoodDialog;
  SessionRecord? _pendingSession;

  void requestMoodCheckIn(SessionRecord session) {
    _pendingSession = session;
    _showMoodDialog = true;
    notifyListeners();
  }

  void submitMood(int rating) {
    if (_pendingSession == null) return;
    _addSession(_pendingSession!.withMood(rating));
    _showMoodDialog = false;
    _pendingSession = null;
    notifyListeners();
  }

  void dismissMood() {
    if (_pendingSession != null) { _addSession(_pendingSession!); _pendingSession = null; }
    _showMoodDialog = false;
    notifyListeners();
  }

  void recordSession(String title, String type, int minutes, {bool showMoodCheckIn = true}) {
    final now = _now();
    final record = SessionRecord(
      id: now.microsecondsSinceEpoch.toString(),
      title: title,
      type: type,
      durationMinutes: minutes,
      timestamp: now,
    );

    if (showMoodCheckIn) {
      requestMoodCheckIn(record);
    } else {
      _addSession(record);
      notifyListeners();
    }
  }

  void _addSession(SessionRecord s) {
    _sessions.insert(0, s);
    _totalSessions++;
    _updateStreak();
    _saveSessions();
  }

  void _saveSessions() {
    _prefs?.setStringList('sessions', _sessions.map((s) => jsonEncode(s.toJson())).toList());
    _prefs?.setInt('total_sessions', _totalSessions);
  }

  List<SoundPreset> _presets = [];
  List<SoundPreset> get presets => List.unmodifiable(_presets);
  void savePreset(String name, Map<String, double> volumes) {
    _presets.insert(0, SoundPreset(name: name, volumes: volumes));
    _savePresets(); notifyListeners();
  }
  void deletePreset(int index) { _presets.removeAt(index); _savePresets(); notifyListeners(); }
  void applyCustomPreset(SoundPreset preset) {
    stopAllAudio();
    preset.volumes.forEach((track, volume) {
      if (volume > 0) {
        updateSoundTrackVolume(track, volume);
      }
    });
    notifyListeners();
  }
  Future<void> startPanicResetCombo() async {
    setPattern(BreathingPattern.relax478);
    await updateSoundTrackVolume('Soft Rain', 0.55);
    notifyListeners();
  }
  void _savePresets() => _prefs?.setStringList('presets', _presets.map((p) => jsonEncode(p.toJson())).toList());

  BreathingPattern _pattern = BreathingPattern.box4444;
  BreathingPattern get pattern => _pattern;
  void setPattern(BreathingPattern p) { _pattern = p; notifyListeners(); }

  String? _selectedStory;
  String? get selectedStory => _selectedStory;
  void setStory(String? s) {
    _selectedStory = s;
    stopAllAudio();

    if (s != null) {
      if (s.contains('Cabin') || s.contains('Rainfall')) {
        updateSoundTrackVolume('Soft Rain', 0.7);
        updateSoundTrackVolume('Cozy Hearth', 0.35);
      } else if (s.contains('Alpine') || s.contains('Forest')) {
        updateSoundTrackVolume('Forest Birds', 0.6);
        updateSoundTrackVolume('Soothing Breeze', 0.3);
      } else if (s.contains('Ocean') || s.contains('Voyage')) {
        updateSoundTrackVolume('Ocean Waves', 0.7);
        updateSoundTrackVolume('Soothing Breeze', 0.3);
      } else if (s.contains('Japanese') || s.contains('Garden')) {
        updateSoundTrackVolume('Bamboo Chimes', 0.5);
        updateSoundTrackVolume('Mountain Stream', 0.4);
      } else if (s.contains('Stargazing') || s.contains('Desert')) {
        updateSoundTrackVolume('Deep Space Drone', 0.6);
        updateSoundTrackVolume('Soothing Breeze', 0.3);
      } else if (s.contains('Cloud') || s.contains('Floating')) {
        updateSoundTrackVolume('Ambient Piano', 0.6);
        updateSoundTrackVolume('Singing Bowls', 0.3);
      } else if (s.contains('Temple') || s.contains('Bells')) {
        updateSoundTrackVolume('Singing Bowls', 0.6);
        updateSoundTrackVolume('Bamboo Chimes', 0.4);
      } else {
        updateSoundTrackVolume('Soft Rain', 0.6);
      }
    }
    notifyListeners();
  }

  // ─── Init ───────────────────────────────────────────────────────────────────
  Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
    _onboardingDone = _prefs!.getBool('onboarding_done') ?? true;
    _streak = _prefs!.getInt('streak') ?? 0;
    _longestStreak = _prefs!.getInt('longest_streak') ?? 0;
    final lastMs = _prefs!.getInt('last_practice_ms') ?? 0;
    if (lastMs > 0) _practicedToday = _sameDay(DateTime.fromMillisecondsSinceEpoch(lastMs), DateTime.now());

    final rawS = _prefs!.getStringList('sessions') ?? [];
    _sessions = rawS.map((s) { try { return SessionRecord.fromJson(jsonDecode(s)); } catch (_) { return null; } })
        .whereType<SessionRecord>().toList();

    final rawP = _prefs!.getStringList('presets') ?? [];
    _presets = rawP.map((s) { try { return SoundPreset.fromJson(jsonDecode(s)); } catch (_) { return null; } })
        .whereType<SoundPreset>().toList();

    final rawRenamed = _prefs!.getString('renamed_presets');
    if (rawRenamed != null) {
      try {
        _renamedPresets = Map<String, String>.from(jsonDecode(rawRenamed) as Map);
      } catch (_) {}
    }

    final savedFavs = _prefs!.getStringList('favorite_sounds');
    if (savedFavs != null) {
      _favoriteSounds = savedFavs.toSet();
    }
    _loadFavorites();

    final savedWallpaperIdx = _prefs!.getInt('app_wallpaper');
    if (savedWallpaperIdx != null && savedWallpaperIdx >= 0 && savedWallpaperIdx < AppWallpaper.values.length) {
      _wallpaper = AppWallpaper.values[savedWallpaperIdx];
    }

    _loadRecents();
    _loadReminder();

    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());

      // Auto-pause when headphones/Bluetooth disconnect (prevents blasting speakers at night)
      session.becomingNoisyEventStream.listen((_) {
        debugPrint('Headphones disconnected, auto-pausing audio to protect sleeper');
        pauseAllAmbientSoundTracks();
        if (_isGuidedPlaying) {
          pauseGuidedSession();
        }
      });
    } catch (e) {
      debugPrint('AudioSession configuration error: $e');
    }

    notifyListeners();
  }

  // Local Cache Persistence for Active Volume Mix
  Map<String, double> get cachedVolumes {
    final raw = _prefs?.getString('cached_volumes');
    if (raw == null) return {};
    try {
      return Map<String, double>.from((jsonDecode(raw) as Map).map((k, v) => MapEntry(k as String, (v as num).toDouble())));
    } catch (_) {
      return {};
    }
  }

  void saveCachedVolumes(Map<String, double> volumes) {
    _prefs?.setString('cached_volumes', jsonEncode(volumes));
  }

  // ─── Retention: Favorites ───────────────────────────────────────────────────
  // Users star a sound; starred sounds appear at the top of the Sounds page.
  // Persisted as a List<String> of sound IDs in SharedPreferences.
  final List<String> _favorites = [];
  List<String> get favorites => List.unmodifiable(_favorites);

  bool isFavoriteSoundId(String soundId) => _favorites.contains(soundId);

  void toggleFavorite(String soundId) {
    if (_favorites.contains(soundId)) {
      _favorites.remove(soundId);
    } else {
      _favorites.insert(0, soundId);  // most recent first
    }
    _saveFavorites();
    notifyListeners();
  }

  void _saveFavorites() =>
      _prefs?.setStringList('favorites', _favorites);

  void _loadFavorites() {
    _favorites
      ..clear()
      ..addAll(_prefs?.getStringList('favorites') ?? const []);
  }

  // ─── Retention: Recently Played ─────────────────────────────────────────────
  // Cap at 20 entries. Oldest falls off. Each entry stores (soundId, timestampMs).
  final List<MapEntry<String, int>> _recentlyPlayed = [];
  List<MapEntry<String, int>> get recentlyPlayed =>
      List.unmodifiable(_recentlyPlayed);

  static const _recentsCap = 20;

  void recordPlay(String soundId) {
    _recentlyPlayed.removeWhere((e) => e.key == soundId);  // dedupe
    _recentlyPlayed.insert(0, MapEntry(soundId, DateTime.now().millisecondsSinceEpoch));
    if (_recentlyPlayed.length > _recentsCap) {
      _recentlyPlayed.removeRange(_recentsCap, _recentlyPlayed.length);
    }
    _saveRecents();
    notifyListeners();
  }

  void _saveRecents() => _prefs?.setString(
      'recents',
      jsonEncode(_recentlyPlayed.map((e) => {'id': e.key, 'ts': e.value}).toList()));

  void _loadRecents() {
    final raw = _prefs?.getString('recents');
    if (raw == null) return;
    try {
      final list = jsonDecode(raw) as List;
      _recentlyPlayed
        ..clear()
        ..addAll(list.map((j) => MapEntry(
            j['id'] as String,
            (j['ts'] as num).toInt())));
    } catch (_) {}
  }

  // ─── Retention: Daily Reminder ──────────────────────────────────────────────
  // Stores a single reminder time (HH:mm). The actual scheduling is handled by
  // the UI layer using flutter_local_notifications; this just persists the
  // preference so the toggle survives restarts.
  bool _reminderEnabled = false;
  int _reminderHour = 22;   // 10pm default — good for sleep audience
  int _reminderMinute = 0;
  bool get reminderEnabled => _reminderEnabled;
  int get reminderHour => _reminderHour;
  int get reminderMinute => _reminderMinute;

  void setReminder({required bool enabled, int? hour, int? minute}) {
    _reminderEnabled = enabled;
    if (hour != null) _reminderHour = hour;
    if (minute != null) _reminderMinute = minute;
    _prefs?.setBool('reminder_enabled', _reminderEnabled);
    _prefs?.setInt('reminder_hour', _reminderHour);
    _prefs?.setInt('reminder_minute', _reminderMinute);
    notifyListeners();
  }

  void _loadReminder() {
    _reminderEnabled = _prefs?.getBool('reminder_enabled') ?? false;
    _reminderHour = _prefs?.getInt('reminder_hour') ?? 22;
    _reminderMinute = _prefs?.getInt('reminder_minute') ?? 0;
  }

  // ─── Retention: Personalized Recommendations ───────────────────────────────
  // Score each ambient sound by:
  //   +5 every time it appears in recents (capped at 25)
  //   +10 if it's favorited
  //   +2 for every time it appears in a completed session (uses session title
  //     prefix match against session records that look like sound titles)
  // Returns the top N sound IDs the user is most likely to want right now.
  List<String> recommendedSounds({int limit = 5}) {
    final scores = <String, double>{};
    for (final r in _recentlyPlayed) {
      scores[r.key] = (scores[r.key] ?? 0) + 5;
    }
    for (final f in _favorites) {
      scores[f] = (scores[f] ?? 0) + 10;
    }
    // Cap per-recent contribution so a single popular sound doesn't dominate
    final sorted = scores.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    // If user has zero history, return a sensible "starter pack" instead of []
    if (sorted.isEmpty) {
      return const ['Soft Rain', 'Ocean Waves', 'Brown Noise', 'Campfire', 'Singing Bowl'];
    }
    return sorted.take(limit).map((e) => e.key).toList();
  }

  // ─── Amplitude helpers (consumed by AnimatedSoundWave via UI) ───────────────
  // Sum of currently-active track volumes, clamped 0..1. The mini-player uses
  // this to scale the soundwave bars so a quiet mix shows short bars and a
  // loud mix shows tall ones.
  double get activeMixAmplitude {
    if (_targetVolumes.isEmpty) return 0.0;
    final sum = _targetVolumes.values.fold<double>(0, (a, b) => a + b);
    return sum.clamp(0.0, 1.0);
  }

  // 0.35 fixed for guided (matches setVolume in playGuidedSession).
  // Returns 0 if not currently playing.
  double get guidanceGuidedAmplitude => _isGuidedPlaying ? 0.35 : 0.0;

  // ─── Helpers ────────────────────────────────────────────────────────────────
  bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  void _updateStreak() {
    if (_practicedToday) return;
    _practicedToday = true;
    if (_sessions.length <= 1) {
      _streak = 1;
    } else {
      final prev = _sessions[1].timestamp;
      final yesterday = DateTime.now().subtract(const Duration(days: 1));
      _streak = (_sameDay(prev, yesterday) || _sameDay(prev, DateTime.now())) ? _streak + 1 : 1;
    }
    if (_streak > _longestStreak) _longestStreak = _streak;
    _prefs?.setInt('streak', _streak);
    _prefs?.setInt('longest_streak', _longestStreak);
    _prefs?.setInt('last_practice_ms', DateTime.now().millisecondsSinceEpoch);
  }

  Future<void> setTrackVolume(String name, double volume) => updateSoundTrackVolume(name, volume);

  // ─── Local Notifications Logic ──────────────────────────────────────────────

  Future<void> scheduleDailyReminder(TimeOfDay time) async {
    try {
      final now = tz.TZDateTime.now(tz.local);
      var scheduledDate = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day,
        time.hour,
        time.minute,
      );
      if (scheduledDate.isBefore(now)) {
        scheduledDate = scheduledDate.add(const Duration(days: 1));
      }
      
      await localNotifications.zonedSchedule(
        0,
        'Time for Mindfulness 🌿',
        'Take a quiet moment to breathe and center yourself.',
        scheduledDate,
        const NotificationDetails(
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
          android: AndroidNotificationDetails(
            'mindfulness_channel',
            'Daily Mindfulness Reminders',
            channelDescription: 'Gentle reminders for daily meditation and restful sleep',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (e) {
      debugPrint("Notification Error: $e");
    }
  }

  Future<void> cancelReminder() async {
    await localNotifications.cancel(0);
  }

  @override
  void dispose() {
    _guidedDisposed = true;
    _subscriptions.removeListener(_subscriptionChanged);
    _subscriptions.dispose();
    ++_guidedRequest;
    _sleepTimer?.cancel();
    _guidedTimer?.cancel();
    _guidedStateSubscription?.cancel();
    _guidedPlaybackSubscription?.cancel();
    _guidedPlayer.dispose();
    for (final subscription in _ambientSubscriptions.values) {
      unawaited(subscription.cancel());
    }
    _ambientSubscriptions.clear();
    for (final subscription in _ambientStateSubscriptions.values) {
      unawaited(subscription.cancel());
    }
    _ambientStateSubscriptions.clear();
    for (final timer in _ambientReadinessTimers.values) {
      timer.cancel();
    }
    _ambientReadinessTimers.clear();
    _ambientPlayRequests.clear();
    for (final player in _audioPlayers.values) {
      unawaited(_releaseAmbient(player));
    }
    _audioPlayers.clear();
    _loadingTracks.clear();
    _startingTracks.clear();
    _targetVolumes.clear();
    super.dispose();
  }
}

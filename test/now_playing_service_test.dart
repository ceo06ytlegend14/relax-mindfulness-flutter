import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:relax_mindfulness/providers/app_state.dart';
import 'package:relax_mindfulness/providers/mixer_controller.dart';
import 'package:relax_mindfulness/services/now_playing_service.dart';

import 'support/fake_ambient_audio_player.dart';
import 'support/fake_mixer_app_state.dart';
import 'support/inert_audio_player.dart';

const _channel = MethodChannel(NowPlayingService.channelName);

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = binding.defaultBinaryMessenger;
  late List<MethodCall> sent;

  Map<Object?, Object?> lastUpdate() =>
      sent.lastWhere((call) => call.method == 'update').arguments
          as Map<Object?, Object?>;

  /// Delivers a lock-screen command the way the native bridge does.
  Future<void> command(String method) async {
    final reply = Completer<ByteData?>();
    await messenger.handlePlatformMessage(
      NowPlayingService.channelName,
      _channel.codec.encodeMethodCall(MethodCall(method)),
      reply.complete,
    );
    _channel.codec.decodeEnvelope((await reply.future)!);
    await pumpEventQueue();
  }

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    sent = [];
    messenger.setMockMethodCallHandler(_channel, (call) async {
      sent.add(call);
      return null;
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(_channel, null);
    debugDefaultTargetPlatformOverride = null;
  });

  group('presentation', () {
    late FakeMixerAppState app;
    late MixerController mixer;
    late NowPlayingService service;

    void start() {
      app = FakeMixerAppState();
      mixer = MixerController(app);
      service = NowPlayingService(app, mixer);
      addTearDown(() {
        service.dispose();
        mixer.dispose();
        app.dispose();
      });
    }

    test('nothing is published until something can be played', () async {
      start();
      app.notifyListeners();
      await command('play');
      await command('toggle');
      expect(sent, isEmpty);
      expect(app.active, isEmpty);
    });

    test('other platforms never use the iOS channel', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      start();
      mixer.applyMix({'Soft Rain': .5});
      // Keep the platform decision made at creation through disposal.
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      service.dispose();
      expect(sent, isEmpty);
    });

    test('a mix is one endless entry named like the mini-player', () {
      start();
      mixer.applyMix({'Soft Rain': .65, 'Coffee Shop': .25}, name: 'Cafe');
      expect(lastUpdate(), {
        'title': 'Cafe',
        'subtitle': 'Sanctuary',
        'playing': true,
      });
      mixer.setVolume('Coffee Shop', .7);
      expect(lastUpdate()['title'], 'Coffee Shop + 1 more');
      mixer.setVolume('Coffee Shop', 0);
      expect(lastUpdate()['title'], 'Soft Rain');
    });

    test('unrelated and volume-only changes do not resend', () {
      start();
      mixer.applyMix({'Soft Rain': .5});
      final count = sent.length;
      mixer.setVolume('Soft Rain', .4);
      app.notifyListeners();
      expect(sent, hasLength(count));
    });

    test('sleep expiry or Stop clears the lock screen', () async {
      start();
      mixer.applyMix({'Soft Rain': .5});
      await app.stopAllAudio();
      expect(sent.last.method, 'clear');
      await command('play');
      expect(app.active, isEmpty);
    });

    test('a timed session shows progress without one-second updates', () async {
      start();
      await app.playGuidedSession('Evening Calm', 10);
      expect(lastUpdate(), {
        'title': 'Evening Calm',
        'subtitle': 'Sanctuary',
        'playing': true,
        'duration': 600,
        'elapsed': 0,
      });
      final count = sent.length;
      for (var i = 0; i < 30; i++) {
        app.guidedSeconds--;
        app.notifyListeners();
      }
      expect(sent, hasLength(count));

      await command('pause');
      expect(app.guidedPlaying, isFalse);
      expect(lastUpdate()['playing'], isFalse);
      expect(lastUpdate()['elapsed'], 30);
      await app.seekGuidedSession(120);
      expect(lastUpdate()['elapsed'], 120);
      app.extendGuidedSession(5);
      expect(lastUpdate()['duration'], 900);

      await command('toggle');
      expect(app.guidedPlaying, isTrue);
      expect(app.guidedRequests, hasLength(1), reason: 'Resume, not restart');
    });

    test('a new mix takes the controls from a paused session', () async {
      start();
      await app.playGuidedSession('Evening Calm', 10);
      mixer.applyMix({'Ocean Waves': .5});
      expect(lastUpdate()['title'], 'Ocean Waves');
      await command('pause');
      expect(app.active, isEmpty);
      await command('play');
      expect(app.active, {'Ocean Waves': .5});
      expect(app.guidedPlaying, isFalse);
    });

    test('disposal clears the entry and ignores later changes', () {
      start();
      mixer.applyMix({'Soft Rain': .5});
      service.dispose();
      expect(sent.last.method, 'clear');
      final count = sent.length;
      mixer.applyMix({'Ocean Waves': .5});
      expect(sent, hasLength(count));
    });

    test('a missing or failing native bridge cannot break playback', () async {
      messenger.setMockMethodCallHandler(_channel, null);
      start();
      mixer.applyMix({'Soft Rain': .5});
      await pumpEventQueue();
      messenger.setMockMethodCallHandler(
        _channel,
        (_) async => throw PlatformException(code: 'invalid_arguments'),
      );
      mixer.applyMix({'Ocean Waves': .5});
      await pumpEventQueue();
      expect(app.active, {'Ocean Waves': .5});
    });
  });

  group('real playback state', () {
    late AppState app;
    late MixerController mixer;
    late NowPlayingService service;
    late List<FakeAmbientAudioPlayer> players;
    late bool holdPlay;

    setUp(() {
      players = [];
      holdPlay = false;
      app = AppState(
        guidedPlayer: InertAudioPlayer(),
        ambientPlayerFactory: () {
          final player = FakeAmbientAudioPlayer()..holdPlay = holdPlay;
          players.add(player);
          return player;
        },
      );
      mixer = MixerController(app);
      service = NowPlayingService(app, mixer);
    });

    tearDown(() {
      service.dispose();
      mixer.dispose();
      app.dispose();
    });

    test('pause and play restore every layer, level and player', () async {
      const levels = {'Soft Rain': .65, 'Ocean Waves': .25};
      mixer.applyMix(levels, name: 'Night');
      await pumpEventQueue();
      app.minimizeAmbientPlayer();
      expect(players, hasLength(2));

      await command('pause');
      expect(players.every((player) => !player.playing), isTrue);
      expect(lastUpdate(), containsPair('playing', false));
      expect(lastUpdate(), containsPair('title', 'Night'));
      await command('pause');
      expect(players.every((player) => !player.playing), isTrue);

      await command('play');
      expect(app.requestedAmbientTracks, levels);
      expect(players, hasLength(2), reason: 'Healthy loops are reused');
      expect(players.every((player) => player.audible), isTrue);
      expect(lastUpdate(), containsPair('playing', true));
      expect(app.isAmbientPlayerExpanded, isFalse);

      final plays = players.map((player) => player.playCalls).toList();
      await command('play');
      expect(players.map((player) => player.playCalls), plays);
      expect(players.every((player) => player.audible), isTrue);

      await command('toggle');
      expect(players.every((player) => !player.playing), isTrue);
    });

    test('an interruption shows Play and can be resumed', () async {
      mixer.applyMix({'Soft Rain': .5});
      await pumpEventQueue();
      players.single.emitState(
        playing: false,
        processingState: ProcessingState.ready,
      );
      await pumpEventQueue();
      expect(lastUpdate()['playing'], isFalse);
      await command('play');
      expect(players.single.audible, isTrue);
      expect(lastUpdate()['playing'], isTrue);
    });

    test('Pause cancels a mix that is still starting', () async {
      holdPlay = true;
      mixer.applyMix({'Soft Rain': .5});
      await pumpEventQueue();
      expect(lastUpdate()['playing'], isTrue);
      await command('pause');
      expect(app.hasAmbientPlaybackRequest, isFalse);
      expect(players.single.disposed, isTrue);
      expect(lastUpdate()['playing'], isFalse);
    });
  });

  test('the iOS bridge handles the same channel and messages', () {
    final source = File('ios/Runner/AppDelegate.swift').readAsStringSync();
    for (final value in [
      NowPlayingService.channelName,
      'play',
      'pause',
      'toggle',
      'update',
      'clear',
      'title',
      'subtitle',
      'playing',
      'duration',
      'elapsed',
    ]) {
      expect(source, contains('"$value"'));
    }
    const artwork = 'assets/images/app_icon.jpg';
    expect(source, contains('"$artwork"'));
    expect(File(artwork).existsSync(), isTrue);
  });
}

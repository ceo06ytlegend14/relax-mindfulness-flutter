import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:relax_mindfulness/components/sanctuary_components.dart';
import 'package:relax_mindfulness/components/sanctuary_icon.dart';
import 'package:relax_mindfulness/components/sleep_timer_sheet.dart';
import 'package:relax_mindfulness/models/sanctuary_catalog.dart';
import 'package:relax_mindfulness/providers/app_state.dart';
import 'package:relax_mindfulness/providers/mixer_controller.dart';
import 'package:relax_mindfulness/theme/mixer_theme.dart';

class SleepScreen extends StatefulWidget {
  const SleepScreen({super.key});

  @override
  State<SleepScreen> createState() => _SleepScreenState();
}

class _SleepScreenState extends State<SleepScreen> {
  Duration _selectedDuration = const Duration(minutes: 30);
  bool _savedStoriesOnly = false;
  bool _showAllStories = false;

  /// Journeys shown before "All journeys" is opened.
  static const _firstStories = 3;

  Future<void> _showTimerPicker() async {
    final app = context.read<AppState>();
    final choice = await showSleepTimerSheet(
      context,
      initialMinutes: _selectedDuration.inMinutes,
      running: app.isSleepTimerRunning,
    );
    if (!mounted) return;
    switch (choice) {
      case StartSleepTimer(:final minutes):
        setState(() => _selectedDuration = Duration(minutes: minutes));
        app.startSleepTimer(minutes);
      case TurnOffSleepTimer():
        app.cancelSleepTimer();
      case null:
        break;
    }
  }

  void _playSoundscape(SleepSoundscape soundscape) {
    HapticFeedback.lightImpact();
    context.read<AppState>().startSleepTimer(soundscape.minutes);
    context.read<MixerController>().applyMix(
      soundscape.levels,
      name: soundscape.title,
    );
  }

  bool _isSoundscapePlaying(AppState app, SleepSoundscape soundscape) {
    final active = app.activeAmbientTracks;
    return active.length == soundscape.levels.length &&
        soundscape.levels.entries.every(
          (entry) => ((active[entry.key] ?? 0) - entry.value).abs() < 0.01,
        );
  }

  bool _isSoundscapeRequested(AppState app, SleepSoundscape soundscape) {
    final requested = app.requestedAmbientTracks;
    return requested.length == soundscape.levels.length &&
        soundscape.levels.entries.every(
          (entry) => ((requested[entry.key] ?? 0) - entry.value).abs() < 0.01,
        );
  }

  String? _pendingLabel(AppState app) {
    if (!app.isAmbientPlaybackPending) return null;
    return app.requestedAmbientTracks.keys.any(
          (name) =>
              app.ambientTrackStatus(name) == AmbientPlaybackStatus.buffering,
        )
        ? 'Buffering…'
        : 'Loading…';
  }

  Future<void> _showStoryActions(SleepStory story) async {
    final app = context.read<AppState>();
    final saved = app.isFavoriteSoundId(story.favoriteId);
    final save = await showCupertinoModalPopup<bool>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: Text(story.title),
        message: Text('${story.minutes} min · ${story.sourceLabel}'),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(context, true),
            child: Text(saved ? 'Remove saved journey' : 'Save journey'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ),
    );
    if (save == true && mounted) app.toggleFavorite(story.favoriteId);
  }

  @override
  Widget build(BuildContext context) => Consumer2<AppState, MixerController>(
    builder: (context, app, mixer, _) => LayoutBuilder(
      builder: (context, constraints) {
        final m = SanctuaryMetrics(constraints.maxWidth);
        final oceanRequested =
            app.getTrackVolume('Ocean Waves') > 0 &&
            app.getTrackVolume('Soft Rain') > 0 &&
            app.requestedAmbientTracks.keys.every(
              (name) => oceanSleepJourney.levels.containsKey(name),
            );
        final oceanPlaying =
            oceanRequested &&
            app.isAmbientTrackPlaying('Ocean Waves') &&
            app.isAmbientTrackPlaying('Soft Rain');
        final savedStories = [
          for (final story in sleepStories)
            if (app.isFavoriteSoundId(story.favoriteId)) story,
        ];
        final stories = _savedStoriesOnly
            ? savedStories
            : _showAllStories
            ? sleepStories
            : sleepStories.take(_firstStories).toList();
        return SanctuaryPageScaffold(
          child: Stack(
            children: [
              SafeArea(
                bottom: false,
                child: CustomScrollView(
                  key: const PageStorageKey('sleep-scroll'),
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          math.max(14.0, m.space(29)),
                          m.space(32),
                          math.max(14.0, m.space(29)),
                          MediaQuery.paddingOf(context).bottom + 150,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 44),
                              child: Text(
                                'Sleep',
                                key: const ValueKey('sleep-title'),
                                style: m.sans(
                                  48,
                                  min: 29,
                                  weight: FontWeight.w700,
                                  height: 1.15,
                                  tracking: -1.4,
                                ),
                              ),
                            ),
                            Text(
                              'Let the day drift away.',
                              style: m.sans(
                                21,
                                min: 12,
                                color: SanctuaryPalette.mist,
                              ),
                            ),
                            SizedBox(height: m.space(22)),
                            _OceanJourney(
                              metrics: m,
                              playing: oceanPlaying,
                              pendingLabel: oceanRequested
                                  ? _pendingLabel(app)
                                  : null,
                              onPressed: () => oceanRequested && mixer.canPause
                                  ? mixer.togglePlayback()
                                  : _playSoundscape(oceanSleepJourney),
                            ),
                            SizedBox(height: m.space(22)),
                            _TimerBar(
                              metrics: m,
                              app: app,
                              onSet: _showTimerPicker,
                            ),
                            SizedBox(height: m.space(34)),
                            SleepSectionHeading('Wind down', metrics: m),
                            SizedBox(height: m.space(10)),
                            SingleChildScrollView(
                              key: const ValueKey('sleep-winddown-tray'),
                              scrollDirection: Axis.horizontal,
                              physics: const BouncingScrollPhysics(),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  for (final soundscape in sleepSoundscapes)
                                    Padding(
                                      padding: EdgeInsets.only(
                                        right: m.space(16),
                                      ),
                                      child: _SoundscapeCard(
                                        soundscape: soundscape,
                                        metrics: m,
                                        playing: _isSoundscapePlaying(
                                          app,
                                          soundscape,
                                        ),
                                        pendingLabel:
                                            _isSoundscapeRequested(
                                              app,
                                              soundscape,
                                            )
                                            ? _pendingLabel(app)
                                            : null,
                                        onPressed: () =>
                                            _isSoundscapeRequested(
                                                  app,
                                                  soundscape,
                                                ) &&
                                                mixer.canPause
                                            ? mixer.togglePlayback()
                                            : _playSoundscape(soundscape),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            SizedBox(height: m.space(34)),
                            SleepSectionHeading(
                              'Nighttime journeys',
                              metrics: m,
                            ),
                            SizedBox(height: m.space(10)),
                            // The filter earns its place once something is saved.
                            if (savedStories.isNotEmpty ||
                                _savedStoriesOnly) ...[
                              Row(
                                children: [
                                  _StoryFilter(
                                    label: 'All',
                                    selected: !_savedStoriesOnly,
                                    metrics: m,
                                    onPressed: () => setState(
                                      () => _savedStoriesOnly = false,
                                    ),
                                  ),
                                  SizedBox(width: m.space(10)),
                                  _StoryFilter(
                                    label: 'My Journeys',
                                    selected: _savedStoriesOnly,
                                    metrics: m,
                                    onPressed: () => setState(
                                      () => _savedStoriesOnly = true,
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: m.space(10)),
                            ],
                            if (stories.isEmpty)
                              _EmptyStories(
                                metrics: m,
                                onBrowse: () =>
                                    setState(() => _savedStoriesOnly = false),
                              ),
                            for (final story in stories)
                              Padding(
                                padding: EdgeInsets.only(bottom: m.space(8)),
                                child: _StoryCard(
                                  story: story,
                                  metrics: m,
                                  saved: app.isFavoriteSoundId(
                                    story.favoriteId,
                                  ),
                                  playing:
                                      app.isGuidedPlaying &&
                                      app.currentGuidedTitle == story.title,
                                  current:
                                      app.currentGuidedTitle == story.title,
                                  onSave: () =>
                                      app.toggleFavorite(story.favoriteId),
                                  onOptions: () => _showStoryActions(story),
                                  onPlay: () {
                                    if (app.isGuidedPlaying &&
                                        app.currentGuidedTitle == story.title) {
                                      app.pauseGuidedSession();
                                    } else {
                                      app.playGuidedSession(
                                        story.title,
                                        story.minutes,
                                      );
                                    }
                                  },
                                ),
                              ),
                            if (!_savedStoriesOnly)
                              Center(
                                child: CupertinoButton(
                                  key: const ValueKey('all-journeys'),
                                  onPressed: () => setState(
                                    () => _showAllStories = !_showAllStories,
                                  ),
                                  child: Text(
                                    _showAllStories
                                        ? 'Show fewer journeys'
                                        : 'All ${sleepStories.length} journeys',
                                    style: m.sans(
                                      22,
                                      min: 13,
                                      color: MixerTheme.mintLight,
                                    ),
                                  ),
                                ),
                              ),
                            SizedBox(height: m.space(8)),
                            SizedBox(
                              width: double.infinity,
                              child: Text(
                                'Touch and hold a journey to save it.\nRepeating 30-second ambient mixes, no spoken stories.',
                                textAlign: TextAlign.center,
                                style: m.sans(
                                  16,
                                  min: 11,
                                  color: SanctuaryPalette.mist,
                                  height: 1.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}

class _TimerBar extends StatelessWidget {
  const _TimerBar({
    required this.metrics,
    required this.app,
    required this.onSet,
  });
  final SanctuaryMetrics metrics;
  final AppState app;
  final VoidCallback onSet;

  @override
  Widget build(BuildContext context) {
    final m = metrics;
    final remaining = app.sleepTimerRemainingSec ?? 0;
    final time =
        '${(remaining ~/ 60).toString().padLeft(2, '0')}:${(remaining % 60).toString().padLeft(2, '0')}';
    return Container(
      key: const ValueKey('sleep-timer-bar'),
      constraints: BoxConstraints(minHeight: math.max(52.0, m.space(68))),
      padding: EdgeInsets.symmetric(horizontal: m.space(23)),
      decoration: sleepSurface(radius: 100, glow: app.isSleepTimerRunning),
      child: Row(
        children: [
          SanctuaryIcon(
            SanctuarySymbol.clock,
            color: SanctuaryPalette.gold,
            size: m.font(28, min: 20),
          ),
          SizedBox(width: m.space(13)),
          Expanded(
            child: Text(
              app.isSleepTimerRunning ? 'Sleep timer · $time' : 'Sleep timer',
              style: m.sans(
                22,
                min: 12.5,
                weight: FontWeight.w600,
                tracking: -0.4,
              ),
            ),
          ),
          CupertinoButton(
            key: ValueKey(
              app.isSleepTimerRunning
                  ? 'cancel-sleep-timer'
                  : 'set-sleep-timer',
            ),
            padding: EdgeInsets.only(left: m.space(10)),
            minSize: 44,
            onPressed: app.isSleepTimerRunning ? app.cancelSleepTimer : onSet,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  app.isSleepTimerRunning ? 'Cancel' : 'Set',
                  style: m.sans(
                    22,
                    min: 13,
                    weight: FontWeight.w500,
                    color: app.isSleepTimerRunning
                        ? SanctuaryPalette.gold
                        : SanctuaryPalette.cream,
                  ),
                ),
                if (!app.isSleepTimerRunning) ...[
                  SizedBox(width: m.space(10)),
                  SanctuaryIcon(
                    SanctuarySymbol.chevronRight,
                    size: m.font(24, min: 15),
                    color: SanctuaryPalette.cream,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OceanJourney extends StatelessWidget {
  const _OceanJourney({
    required this.metrics,
    required this.playing,
    required this.pendingLabel,
    required this.onPressed,
  });
  final SanctuaryMetrics metrics;
  final bool playing;
  final String? pendingLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final m = metrics;
    return Container(
      key: const ValueKey('moonlit-ocean-journey'),
      clipBehavior: Clip.antiAlias,
      decoration: sleepSurface(radius: math.max(23.0, m.space(32)), glow: true),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: math.max(218.0, m.space(348))),
        child: Stack(
          children: [
            Positioned.fill(
              child: Image.asset(
                oceanSleepJourney.artwork,
                fit: BoxFit.cover,
                alignment: const Alignment(0.45, 0),
                color: const Color(0x775A8AFF),
                colorBlendMode: BlendMode.softLight,
                excludeFromSemantics: true,
              ),
            ),
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Color(0xD208244A),
                      Color(0x500E2E65),
                      Color(0x08041832),
                    ],
                    stops: [0, 0.52, 1],
                  ),
                ),
              ),
            ),
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x00233F76),
                      Color(0x00233F76),
                      Color(0x8A04182D),
                    ],
                    stops: [0, 0.5, 1],
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.all(math.max(17.0, m.space(29))),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: m.space(17),
                          vertical: m.space(8),
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xE80D223C),
                          borderRadius: BorderRadius.circular(100),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SanctuaryIcon(
                              SanctuarySymbol.moon,
                              size: m.font(20, min: 12),
                              color: SanctuaryPalette.gold,
                            ),
                            SizedBox(width: m.space(8)),
                            Text(
                              'Tonight’s Journey',
                              style: m.sans(
                                19,
                                min: 11,
                                color: SanctuaryPalette.gold,
                                weight: FontWeight.w500,
                                height: 1.1,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: m.space(16)),
                  Text(
                    'Ocean Sleep',
                    style: m.sans(
                      55,
                      min: 31,
                      weight: FontWeight.w700,
                      height: 1.1,
                      tracking: -1.2,
                    ),
                  ),
                  SizedBox(height: m.space(5)),
                  Text(
                    pendingLabel ??
                        '${oceanSleepJourney.minutes} min · Ocean + Rain',
                    style: m.sans(23, min: 13, color: const Color(0xFFD3E0FF)),
                  ),
                  SizedBox(height: m.space(30)),
                  SanctuaryPillButton(
                    buttonKey: const ValueKey('begin-ocean-sleep'),
                    label: pendingLabel != null
                        ? 'Cancel Sleep'
                        : playing
                        ? 'Pause Sleep'
                        : 'Begin Sleep',
                    symbol: pendingLabel != null
                        ? SanctuarySymbol.close
                        : playing
                        ? SanctuarySymbol.pause
                        : SanctuarySymbol.play,
                    metrics: m,
                    glow: true,
                    onPressed: onPressed,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SoundscapeCard extends StatelessWidget {
  const _SoundscapeCard({
    required this.soundscape,
    required this.metrics,
    required this.playing,
    required this.pendingLabel,
    required this.onPressed,
  });
  final SleepSoundscape soundscape;
  final SanctuaryMetrics metrics;
  final bool playing;
  final String? pendingLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final m = metrics;
    // Four compact covers fit an ordinary phone, as in the preferred design.
    // Larger accessibility text may use wider cards; the tray still scrolls.
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final size = math.max(84.0, m.space(174)) * math.max(1.0, textScale);
    return Semantics(
      label:
          '${pendingLabel != null
              ? 'Cancel pending'
              : playing
              ? 'Pause'
              : 'Play'} ${soundscape.title}, ${soundscape.minutes} minutes',
      button: true,
      onTap: onPressed,
      excludeSemantics: true,
      child: CupertinoButton(
        key: ValueKey('soundscape-${soundscape.id}'),
        padding: EdgeInsets.zero,
        onPressed: onPressed,
        child: Container(
          width: size,
          clipBehavior: Clip.antiAlias,
          decoration: sleepSurface(
            radius: math.max(18.0, m.space(23)),
            glow: playing,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: size,
                height: size * 0.95,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(
                      soundscape.artwork,
                      fit: BoxFit.cover,
                      excludeFromSemantics: true,
                    ),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.transparent,
                            Color(0x80091B38),
                          ],
                          stops: [0, 0.5, 1],
                        ),
                      ),
                    ),
                    Positioned(
                      right: m.space(11),
                      bottom: m.space(11),
                      child: Container(
                        padding: EdgeInsets.all(math.max(7.0, m.space(8))),
                        decoration: BoxDecoration(
                          color: const Color(0xF20D223C),
                          shape: BoxShape.circle,
                        ),
                        child: SanctuaryIcon(
                          pendingLabel != null
                              ? SanctuarySymbol.close
                              : playing
                              ? SanctuarySymbol.pause
                              : SanctuarySymbol.play,
                          size: m.font(24, min: 17),
                          color: SanctuaryPalette.cream,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  m.space(12),
                  m.space(8),
                  m.space(9),
                  m.space(11),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      soundscape.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: m.sans(
                        19,
                        min: 11.5,
                        weight: FontWeight.w600,
                        tracking: -0.3,
                      ),
                    ),
                    SizedBox(height: m.space(3)),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            pendingLabel ?? '${soundscape.minutes} min',
                            style: m.sans(
                              17,
                              min: 10.5,
                              color: SanctuaryPalette.mist,
                            ),
                          ),
                        ),
                        SanctuaryIcon(
                          SanctuarySymbol.sounds,
                          size: m.font(20, min: 13),
                          color: SanctuaryPalette.mint,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StoryFilter extends StatelessWidget {
  const _StoryFilter({
    required this.label,
    required this.selected,
    required this.metrics,
    required this.onPressed,
  });
  final String label;
  final bool selected;
  final SanctuaryMetrics metrics;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    child: CupertinoButton(
      key: ValueKey('stories-$label'),
      minSize: 44,
      padding: EdgeInsets.zero,
      onPressed: onPressed,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: metrics.space(27),
          vertical: metrics.space(11),
        ),
        decoration: pillDecoration(radius: 100, selected: selected),
        child: Text(
          label,
          style: metrics
              .sans(
                20,
                min: 12,
                color: selected ? Colors.white : SanctuaryPalette.mist,
                weight: selected ? FontWeight.w600 : FontWeight.w400,
              )
              .copyWith(decoration: TextDecoration.none),
        ),
      ),
    ),
  );
}

/// Picture, name and play. The heart shows on the journey that is open; any
/// other journey is saved with a touch and hold.
class _StoryCard extends StatelessWidget {
  const _StoryCard({
    required this.story,
    required this.metrics,
    required this.saved,
    required this.playing,
    required this.current,
    required this.onSave,
    required this.onOptions,
    required this.onPlay,
  });
  final SleepStory story;
  final SanctuaryMetrics metrics;
  final bool saved, playing, current;
  final VoidCallback onSave, onOptions, onPlay;

  @override
  Widget build(BuildContext context) {
    final m = metrics;
    return Semantics(
      hint: 'Long press for save options',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onLongPress: onOptions,
        child: Container(
          key: ValueKey('story-${story.id}'),
          padding: EdgeInsets.all(m.space(14)),
          decoration: current
              ? sleepSurface(radius: m.space(28), glow: true)
              : null,
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(m.space(20)),
                child: Image.asset(
                  story.artwork,
                  width: math.max(52.0, m.space(88)),
                  height: math.max(52.0, m.space(88)),
                  fit: BoxFit.cover,
                  excludeFromSemantics: true,
                ),
              ),
              SizedBox(width: m.space(20)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      story.title,
                      style: m.sans(24, min: 14.5, weight: FontWeight.w600),
                    ),
                    SizedBox(height: m.space(5)),
                    Text(
                      '${story.minutes} min · ${story.sourceLabel}',
                      key: ValueKey('story-sources-${story.id}'),
                      style: m.sans(
                        17,
                        min: 11,
                        color: SanctuaryPalette.mist,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              if (current)
                CupertinoButton(
                  key: ValueKey('save-story-${story.id}'),
                  padding: EdgeInsets.zero,
                  minSize: 44,
                  onPressed: onSave,
                  child: Semantics(
                    label: '${saved ? 'Unsave' : 'Save'} ${story.title}',
                    button: true,
                    child: SanctuaryIcon(
                      saved ? SanctuarySymbol.heartFill : SanctuarySymbol.heart,
                      size: m.font(26, min: 20),
                      color: saved
                          ? SanctuaryPalette.mint
                          : SanctuaryPalette.mist,
                    ),
                  ),
                ),
              CupertinoButton(
                key: ValueKey('play-story-${story.id}'),
                padding: EdgeInsets.zero,
                minSize: 44,
                onPressed: onPlay,
                child: Semantics(
                  label: '${playing ? 'Pause' : 'Play'} ${story.title}',
                  button: true,
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: MixerTheme.softControl,
                    ),
                    child: Center(
                      child: SanctuaryIcon(
                        playing ? SanctuarySymbol.pause : SanctuarySymbol.play,
                        size: m.font(23, min: 18),
                        color: SanctuaryPalette.mint,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyStories extends StatelessWidget {
  const _EmptyStories({required this.metrics, required this.onBrowse});
  final SanctuaryMetrics metrics;
  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: EdgeInsets.all(metrics.space(30)),
    decoration: sleepSurface(radius: metrics.space(24)),
    child: Column(
      children: [
        const SanctuaryIcon(
          SanctuarySymbol.book,
          color: SanctuaryPalette.lavender,
          size: 32,
        ),
        SizedBox(height: metrics.space(14)),
        Text(
          'Your quiet collection',
          style: metrics.sans(25, min: 17, weight: FontWeight.w600),
        ),
        SizedBox(height: metrics.space(7)),
        Text(
          'Touch and hold a journey to keep it close.',
          style: metrics.sans(19, min: 12, color: SanctuaryPalette.mist),
          textAlign: TextAlign.center,
        ),
        CupertinoButton(
          onPressed: onBrowse,
          child: Text(
            'Browse all journeys',
            style: metrics.sans(20, min: 13, color: SanctuaryPalette.gold),
          ),
        ),
      ],
    ),
  );
}

import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:relax_mindfulness/components/sanctuary_components.dart';
import 'package:relax_mindfulness/components/sanctuary_icon.dart';
import 'package:relax_mindfulness/models/mixer_catalog.dart';
import 'package:relax_mindfulness/models/sanctuary_catalog.dart';
import 'package:relax_mindfulness/providers/app_state.dart';
import 'package:relax_mindfulness/providers/mixer_controller.dart';
import 'package:relax_mindfulness/screens/wellbeing_screen.dart';
import 'package:relax_mindfulness/theme/mixer_theme.dart';

/// A daily dashboard, not a second copy of the Sounds mixer. Playback uses the
/// same selection/controller as Sounds; arriving here never starts audio.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  static const _weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  static String _partOfDay(int hour) => hour < 12
      ? 'morning'
      : hour < 17
      ? 'afternoon'
      : 'evening';

  String _greeting() => 'Good ${_partOfDay(DateTime.now().hour)}';

  String _today() {
    final now = DateTime.now();
    return '${_weekdays[now.weekday - 1]} ${_partOfDay(now.hour)}';
  }

  String _invitation() => switch (_partOfDay(DateTime.now().hour)) {
    'morning' => 'Take a deep breath. Let’s begin gently.',
    'afternoon' => 'Take a deep breath. Let’s slow down a little.',
    _ => 'Take a deep breath. Let’s relax tonight.',
  };

  void _dailySession(AppState app) {
    HapticFeedback.lightImpact();
    if (app.isGuidedPlaying &&
        app.currentGuidedTitle == dailyMeditation.title) {
      app.pauseGuidedSession();
    } else {
      app.playGuidedSession(dailyMeditation.title, dailyMeditation.minutes);
    }
  }

  void _toggleSoundscape(AppState app, MixerController mixer) {
    HapticFeedback.lightImpact();
    if (app.hasAmbientPlaybackRequest) {
      mixer.togglePlayback();
    } else {
      final selected = Map<String, double>.of(mixer.levels)
        ..removeWhere((_, volume) => volume <= 0);
      mixer.applyMix(
        selected.isEmpty ? {'Soft Rain': 0.3} : selected,
        name: mixer.preset,
      );
    }
  }

  @override
  Widget build(BuildContext context) => Consumer2<AppState, MixerController>(
    builder: (context, app, mixer, _) => LayoutBuilder(
      builder: (context, constraints) {
        final m = MixerMetrics(constraints.maxWidth);
        final side = m.space(36);
        final dailyPlaying =
            app.isGuidedPlaying &&
            app.currentGuidedTitle == dailyMeditation.title;
        return SanctuaryPageScaffold(
          child: SingleChildScrollView(
            key: const PageStorageKey('home-dashboard-scroll'),
            padding: EdgeInsets.only(
              bottom:
                  MediaQuery.paddingOf(context).bottom +
                  (app.hasGuidedSession ||
                          app.hasAmbientSession ||
                          app.hasAmbientPlaybackRequest
                      ? 130
                      : 36),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _HomeHeader(
                  metrics: m,
                  side: side,
                  today: _today(),
                  greeting: _greeting(),
                  invitation: _invitation(),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: side),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _MoodSection(
                        metrics: m,
                        app: app,
                        calmCard: _DailyHomeCard(
                          metrics: m,
                          playing: dailyPlaying,
                          resumable:
                              app.currentGuidedTitle == dailyMeditation.title,
                          onPressed: () => _dailySession(app),
                        ),
                      ),
                      SizedBox(height: m.space(44)),
                      _HomeSectionHeading(
                        'Continue',
                        metrics: m,
                        trailing: CupertinoButton(
                          key: const ValueKey('home-edit-mix'),
                          padding: EdgeInsets.zero,
                          minSize: 44,
                          onPressed: () => app.setTab(AppTab.sounds),
                          child: Semantics(
                            label: 'Open sound mixer',
                            excludeSemantics: true,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Open mixer',
                                  style: m.text(21, color: MixerTheme.muted),
                                ),
                                SizedBox(width: m.space(8)),
                                SanctuaryIcon(
                                  SanctuarySymbol.arrowRight,
                                  size: m.font(22),
                                  color: MixerTheme.muted,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      SizedBox(height: m.space(14)),
                      _HomeSoundscape(
                        app: app,
                        mixer: mixer,
                        metrics: m,
                        onToggle: () => _toggleSoundscape(app, mixer),
                      ),
                      SizedBox(height: m.space(44)),
                      _HomeSectionHeading('Explore', metrics: m),
                      SizedBox(height: m.space(18)),
                      _Rise(
                        order: 1,
                        child: Row(
                          children: [
                            for (final action in const [
                              (AppTab.sounds, SanctuarySymbol.sounds, 'Sounds'),
                              (
                                AppTab.meditate,
                                SanctuarySymbol.meditate,
                                'Meditate',
                              ),
                              (AppTab.sleep, SanctuarySymbol.sleep, 'Sleep'),
                            ]) ...[
                              if (action.$1 != AppTab.sounds)
                                SizedBox(width: m.space(18)),
                              Expanded(
                                child: _HomeAction(
                                  metrics: m,
                                  symbol: action.$2,
                                  label: action.$3,
                                  onPressed: () => app.setTab(action.$1),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      SizedBox(height: m.space(22)),
                      CupertinoButton(
                        key: const ValueKey('home-wellbeing'),
                        padding: EdgeInsets.zero,
                        onPressed: () => Navigator.of(context).push(
                          CupertinoPageRoute<void>(
                            builder: (_) => const WellbeingScreen(),
                          ),
                        ),
                        child: _HomeSurface(
                          key: const ValueKey('home-surface-wellbeing'),
                          metrics: m,
                          padding: EdgeInsets.all(m.space(24)),
                          child: Row(
                            children: [
                              _IconDisc(
                                metrics: m,
                                symbol: SanctuarySymbol.leaf,
                              ),
                              SizedBox(width: m.space(20)),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Your wellbeing',
                                      style: m.text(
                                        25,
                                        weight: FontWeight.w600,
                                      ),
                                    ),
                                    SizedBox(height: m.space(4)),
                                    Text(
                                      'Breathing, progress & backup',
                                      style: m.text(
                                        21,
                                        color: MixerTheme.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              SanctuaryIcon(
                                SanctuarySymbol.arrowRight,
                                size: m.font(24),
                                color: MixerTheme.muted,
                              ),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(height: m.space(30)),
                      Center(
                        child: Text(
                          'No rush. Your quiet moment is here.',
                          style: m.text(21, color: MixerTheme.muted),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

/// A full-bleed night scene that fades into the sky, with the greeting on it.
class _HomeHeader extends StatelessWidget {
  const _HomeHeader({
    required this.metrics,
    required this.side,
    required this.today,
    required this.greeting,
    required this.invitation,
  });
  final MixerMetrics metrics;
  final double side;
  final String today, greeting, invitation;

  static const image = 'assets/images/sleep/night_forest.webp';

  @override
  Widget build(BuildContext context) {
    final m = metrics;
    final top = MediaQuery.paddingOf(context).top;
    return Stack(
      children: [
        Positioned.fill(
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (rect) => const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFFFFFFF), Color(0xFFFFFFFF), Color(0x00FFFFFF)],
              stops: [0, 0.62, 1],
            ).createShader(rect),
            child: Image.asset(
              image,
              fit: BoxFit.cover,
              // Keep the moon and the tops of the pines in view.
              alignment: const Alignment(0, 0.05),
              excludeFromSemantics: true,
            ),
          ),
        ),
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x590B0A2E), Color(0x000B0A2E)],
                stops: [0, 0.35],
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            side,
            top + m.space(44),
            side,
            m.space(340),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(today, style: m.text(23, color: MixerTheme.muted)),
              SizedBox(height: m.space(6)),
              Semantics(
                header: true,
                child: Text(
                  greeting,
                  key: const ValueKey('home-title'),
                  style: m.text(58, weight: FontWeight.w700, height: 1.1),
                ),
              ),
              SizedBox(height: m.space(10)),
              Text(
                invitation,
                key: const ValueKey('home-invitation'),
                style: m.text(23, color: const Color(0xFFDADCF5), height: 1.4),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HomeSurface extends StatelessWidget {
  const _HomeSurface({
    required this.child,
    required this.metrics,
    required this.padding,
    super.key,
  });

  final Widget child;
  final MixerMetrics metrics;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: panelDecoration(radius: metrics.space(30)),
    child: Padding(padding: padding, child: child),
  );
}

class _IconDisc extends StatelessWidget {
  const _IconDisc({required this.metrics, required this.symbol});
  final MixerMetrics metrics;
  final SanctuarySymbol symbol;

  @override
  Widget build(BuildContext context) => Container(
    width: math.max(36.0, metrics.space(68)),
    height: math.max(36.0, metrics.space(68)),
    decoration: BoxDecoration(
      color: const Color(0x295B5EF0),
      borderRadius: BorderRadius.circular(metrics.space(20)),
    ),
    alignment: Alignment.center,
    child: SanctuaryIcon(
      symbol,
      size: math.max(18.0, metrics.space(32)),
      color: MixerTheme.mint,
    ),
  );
}

enum _HomeMood { calm, sleep, focus }

/// Mood & volume: choose how you want to feel, set the ambient level, and the
/// suggestion underneath follows the mood. Choosing a mood never starts audio.
class _MoodSection extends StatefulWidget {
  const _MoodSection({
    required this.metrics,
    required this.app,
    required this.calmCard,
  });
  final MixerMetrics metrics;
  final AppState app;
  final Widget calmCard;

  @override
  State<_MoodSection> createState() => _MoodSectionState();
}

class _MoodSectionState extends State<_MoodSection> {
  _HomeMood _mood = _HomeMood.calm;

  @override
  Widget build(BuildContext context) {
    final m = widget.metrics;
    final app = widget.app;
    final level = app.ambientLevel;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          key: const ValueKey('home-surface-mood'),
          padding: EdgeInsets.all(m.space(8)),
          decoration: pillDecoration(radius: 100),
          child: Row(
            children: [
              for (final (mood, symbol, label) in const [
                (_HomeMood.calm, SanctuarySymbol.waves, 'Calm'),
                (_HomeMood.sleep, SanctuarySymbol.moon, 'Sleep'),
                (_HomeMood.focus, SanctuarySymbol.focus, 'Focus'),
              ]) ...[
                if (mood != _HomeMood.calm) SizedBox(width: m.space(6)),
                Expanded(
                  child: _MoodPill(
                    metrics: m,
                    symbol: symbol,
                    label: label,
                    selected: _mood == mood,
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      setState(() => _mood = mood);
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
        SizedBox(height: m.space(22)),
        Row(
          children: [
            Text('Volume', style: m.text(22, weight: FontWeight.w500)),
            Expanded(
              child: Material(
                type: MaterialType.transparency,
                child: SliderTheme(
                  data: SliderThemeData(
                    trackHeight: 4,
                    activeTrackColor: MixerTheme.primary,
                    inactiveTrackColor: const Color(0xFF2A2E62),
                    thumbColor: CupertinoColors.white,
                    overlayColor: const Color(0x225B5EF0),
                    thumbShape: const RoundSliderThumbShape(
                      enabledThumbRadius: 10,
                      elevation: 0,
                    ),
                  ),
                  child: Slider(
                    key: const ValueKey('home-ambient-slider'),
                    value: level,
                    semanticFormatterCallback: (value) =>
                        'Ambient level ${(value * 100).round()} percent',
                    onChanged: app.setAmbientLevel,
                  ),
                ),
              ),
            ),
            Text(
              '${(level * 100).round()}%',
              key: const ValueKey('home-ambient-level'),
              style: m.text(21, color: MixerTheme.muted),
            ),
          ],
        ),
        SizedBox(height: m.space(22)),
        _Rise(
          order: 0,
          child: switch (_mood) {
            _HomeMood.calm => widget.calmCard,
            _HomeMood.sleep => _MoodPick(
              metrics: m,
              image: 'assets/images/sleep/moonlit_ocean.webp',
              tag: 'For tonight',
              title: 'Wind down for the night',
              detail: 'Sleep stories, a fade-out timer and night sounds',
              action: 'Open Sleep',
              onPressed: () => app.setTab(AppTab.sleep),
            ),
            _HomeMood.focus => _MoodPick(
              metrics: m,
              image: 'assets/images/mixer/noise_cover.webp',
              tag: 'For focus',
              title: 'Build a focus mix',
              detail: 'Steady noise and soft rain to hold your attention',
              action: 'Open Sounds',
              onPressed: () => app.setTab(AppTab.sounds),
            ),
          },
        ),
      ],
    );
  }
}

class _MoodPill extends StatelessWidget {
  const _MoodPill({
    required this.metrics,
    required this.symbol,
    required this.label,
    required this.selected,
    required this.onPressed,
  });
  final MixerMetrics metrics;
  final SanctuarySymbol symbol;
  final String label;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final m = metrics;
    return Semantics(
      selected: selected,
      button: true,
      child: CupertinoButton(
        key: ValueKey('home-mood-${label.toLowerCase()}'),
        minSize: 44,
        padding: EdgeInsets.zero,
        onPressed: onPressed,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          constraints: const BoxConstraints(minHeight: 44),
          padding: EdgeInsets.symmetric(horizontal: m.space(6)),
          decoration: selected
              ? accentDecoration()
              : const BoxDecoration(
                  borderRadius: BorderRadius.all(Radius.circular(100)),
                ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SanctuaryIcon(
                symbol,
                size: math.max(15.0, m.space(26)),
                color: selected ? MixerTheme.onPrimary : MixerTheme.muted,
              ),
              SizedBox(width: m.space(8)),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: m.text(
                    21,
                    color: selected ? MixerTheme.onPrimary : MixerTheme.muted,
                    weight: selected ? FontWeight.w600 : FontWeight.w500,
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

/// The large picture card under the mood selector: a scene, a small tag, a
/// clear title and one action.
class _PhotoCard extends StatelessWidget {
  const _PhotoCard({
    required this.metrics,
    required this.image,
    required this.tag,
    required this.title,
    required this.detail,
    required this.action,
    super.key,
  });
  final MixerMetrics metrics;
  final String image, tag, title;
  final Widget detail, action;

  @override
  Widget build(BuildContext context) {
    final m = metrics;
    final radius = BorderRadius.circular(math.max(18.0, m.space(34)));
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(color: MixerTheme.panelBorder),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          children: [
            const SizedBox(width: double.infinity),
            Positioned.fill(
              child: Image.asset(
                image,
                fit: BoxFit.cover,
                alignment: Alignment.centerRight,
                excludeFromSemantics: true,
              ),
            ),
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x000B0A2E), Color(0xE60B0A2E)],
                    stops: [0.2, 1],
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                m.space(30),
                m.space(150),
                m.space(30),
                m.space(28),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: m.space(14),
                      vertical: m.space(5),
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0x995B5EF0),
                      borderRadius: BorderRadius.circular(m.space(10)),
                    ),
                    child: Text(
                      tag,
                      style: m.text(17, weight: FontWeight.w600),
                    ),
                  ),
                  SizedBox(height: m.space(12)),
                  Text(
                    title,
                    style: m.text(40, weight: FontWeight.w700, height: 1.1),
                  ),
                  SizedBox(height: m.space(8)),
                  detail,
                  SizedBox(height: m.space(20)),
                  action,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MoodPick extends StatelessWidget {
  const _MoodPick({
    required this.metrics,
    required this.image,
    required this.tag,
    required this.title,
    required this.detail,
    required this.action,
    required this.onPressed,
  });
  final MixerMetrics metrics;
  final String image, tag, title, detail, action;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final m = metrics;
    return _PhotoCard(
      key: const ValueKey('home-mood-pick'),
      metrics: m,
      image: image,
      tag: tag,
      title: title,
      detail: Text(detail, style: m.text(20, color: const Color(0xFFD5D8F0))),
      action: _HomePill(
        buttonKey: const ValueKey('home-mood-pick-action'),
        metrics: m,
        label: action,
        symbol: SanctuarySymbol.arrowRight,
        onPressed: onPressed,
      ),
    );
  }
}

class _HomeSectionHeading extends StatelessWidget {
  const _HomeSectionHeading(this.label, {required this.metrics, this.trailing});
  final String label;
  final MixerMetrics metrics;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Semantics(
          header: true,
          child: Text(label, style: metrics.text(28, weight: FontWeight.w700)),
        ),
      ),
      if (trailing != null) trailing!,
    ],
  );
}

class _DailyHomeCard extends StatelessWidget {
  const _DailyHomeCard({
    required this.metrics,
    required this.playing,
    required this.resumable,
    required this.onPressed,
  });
  final MixerMetrics metrics;
  final bool playing, resumable;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final m = metrics;
    return _PhotoCard(
      key: const ValueKey('home-daily-card'),
      metrics: m,
      image: dailyMeditation.backdrop,
      tag: 'Today’s practice',
      title: dailyMeditation.title,
      detail: Text(
        '${dailyMeditation.minutes} min · ${dailyMeditation.sourceLabel}',
        key: const ValueKey('home-daily-sources'),
        style: m.text(20, color: const Color(0xFFD5D8F0), height: 1.4),
      ),
      action: _HomePill(
        buttonKey: const ValueKey('home-daily'),
        metrics: m,
        label: playing
            ? 'Pause session'
            : resumable
            ? 'Resume session'
            : 'Begin session',
        symbol: playing ? SanctuarySymbol.pause : SanctuarySymbol.play,
        onPressed: onPressed,
      ),
    );
  }
}

class _HomeAction extends StatelessWidget {
  const _HomeAction({
    required this.metrics,
    required this.symbol,
    required this.label,
    required this.onPressed,
  });
  final MixerMetrics metrics;
  final SanctuarySymbol symbol;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final m = metrics;
    return CupertinoButton(
      key: ValueKey('home-open-${label.toLowerCase()}'),
      padding: EdgeInsets.zero,
      minSize: 44,
      onPressed: () {
        HapticFeedback.selectionClick();
        onPressed();
      },
      child: Container(
        key: ValueKey('home-surface-${label.toLowerCase()}'),
        width: double.infinity,
        padding: EdgeInsets.symmetric(
          vertical: math.max(12.0, m.space(26)),
          horizontal: m.space(8),
        ),
        decoration: panelDecoration(radius: m.space(28)),
        child: Column(
          children: [
            SanctuaryIcon(
              symbol,
              size: math.max(22.0, m.space(44)),
              color: MixerTheme.mint,
            ),
            SizedBox(height: m.space(12)),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: m.text(21, weight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

/// Fades and lifts a section into place once; instant when motion is reduced.
class _Rise extends StatelessWidget {
  const _Rise({required this.order, required this.child});
  final int order;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 420 + order * 90),
      curve: Interval(
        (order * 90) / (420 + order * 90),
        1,
        curve: Curves.easeOutCubic,
      ),
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, (1 - t) * 14),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

class _HomeSoundscape extends StatelessWidget {
  const _HomeSoundscape({
    required this.app,
    required this.mixer,
    required this.metrics,
    required this.onToggle,
  });
  final AppState app;
  final MixerController mixer;
  final MixerMetrics metrics;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final m = metrics;
    final selected =
        mixer.levels.entries.where((entry) => entry.value > 0).toList()
          ..sort((a, b) => b.value.compareTo(a.value));
    final first = selected.isEmpty ? null : selected.first.key;
    final title =
        mixer.preset ??
        (first == null
            ? 'A fresh soundscape'
            : selected.length == 1
            ? first
            : '$first + ${selected.length - 1} more');
    final active = mixer.isPlaying;
    final preparing = mixer.isPreparing;
    final track = allMixerTracks.where((track) => track.name == first);
    final artwork = track.isEmpty ? null : track.first.artwork;
    return _HomeSurface(
      key: const ValueKey('home-surface-soundscape'),
      metrics: m,
      padding: EdgeInsets.all(m.space(18)),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(m.space(20)),
            child: Image.asset(
              artwork ?? 'assets/images/sleep/continue_listening.webp',
              width: m.space(110),
              height: m.space(110),
              fit: BoxFit.cover,
              excludeFromSemantics: true,
            ),
          ),
          SizedBox(width: m.space(22)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  key: const ValueKey('home-mix-name'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: m.text(27, weight: FontWeight.w600),
                ),
                SizedBox(height: m.space(6)),
                Text(
                  mixer.playbackStatusLabel,
                  key: const ValueKey('home-mix-status'),
                  style: m.text(20, color: MixerTheme.muted),
                ),
              ],
            ),
          ),
          SizedBox(width: m.space(12)),
          CupertinoButton(
            key: const ValueKey('home-mix-toggle'),
            padding: EdgeInsets.zero,
            onPressed: onToggle,
            child: Semantics(
              label: mixer.transportLabel,
              child: Container(
                width: math.max(44.0, m.space(76)),
                height: math.max(44.0, m.space(76)),
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0x1FFFFFFF),
                ),
                alignment: Alignment.center,
                child: SanctuaryIcon(
                  preparing
                      ? SanctuarySymbol.close
                      : active
                      ? SanctuarySymbol.pause
                      : SanctuarySymbol.play,
                  size: m.font(28),
                  color: MixerTheme.text,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HomePill extends StatelessWidget {
  const _HomePill({
    required this.buttonKey,
    required this.metrics,
    required this.label,
    required this.symbol,
    required this.onPressed,
  });
  final Key buttonKey;
  final MixerMetrics metrics;
  final String label;
  final SanctuarySymbol symbol;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => CupertinoButton(
    key: buttonKey,
    padding: EdgeInsets.zero,
    minSize: 44,
    onPressed: onPressed,
    child: Container(
      constraints: const BoxConstraints(minHeight: 44),
      padding: EdgeInsets.symmetric(horizontal: metrics.space(28)),
      decoration: accentDecoration(),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SanctuaryIcon(
            symbol,
            size: metrics.font(22),
            color: MixerTheme.onPrimary,
          ),
          SizedBox(width: metrics.space(10)),
          Flexible(
            child: Text(
              label,
              style: metrics.text(
                21,
                weight: FontWeight.w600,
                color: MixerTheme.onPrimary,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

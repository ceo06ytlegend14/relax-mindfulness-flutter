import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:relax_mindfulness/components/sanctuary_icon.dart';
import 'package:relax_mindfulness/theme/mixer_theme.dart';

/// What the sleep timer sheet asks for: start a timer, or turn one off.
sealed class SleepTimerChoice {
  const SleepTimerChoice();
}

class StartSleepTimer extends SleepTimerChoice {
  const StartSleepTimer(this.minutes);
  final int minutes;
}

class TurnOffSleepTimer extends SleepTimerChoice {
  const TurnOffSleepTimer();
}

/// Opens the shared sleep timer sheet. Returns null when dismissed.
Future<SleepTimerChoice?> showSleepTimerSheet(
  BuildContext context, {
  int initialMinutes = 30,
  bool running = false,
}) => showCupertinoModalPopup<SleepTimerChoice>(
  context: context,
  builder: (_) =>
      SleepTimerSheet(initialMinutes: initialMinutes, running: running),
);

/// A calm sheet: a glowing ring with the chosen minutes, a row of minute
/// pills, one clear Start button and, while a timer runs, a way to turn it off.
class SleepTimerSheet extends StatefulWidget {
  const SleepTimerSheet({
    this.initialMinutes = 30,
    this.running = false,
    super.key,
  });

  static const choices = [15, 30, 45, 60, 90];

  final int initialMinutes;
  final bool running;

  @override
  State<SleepTimerSheet> createState() => _SleepTimerSheetState();
}

class _SleepTimerSheetState extends State<SleepTimerSheet> {
  late int _minutes = SleepTimerSheet.choices.contains(widget.initialMinutes)
      ? widget.initialMinutes
      : 30;

  static TextStyle _type(
    double size, {
    Color color = MixerTheme.text,
    FontWeight weight = FontWeight.w400,
    double height = 1.25,
  }) => TextStyle(
    fontFamily: MixerTheme.font,
    fontSize: size,
    color: color,
    fontWeight: weight,
    height: height,
    decoration: TextDecoration.none,
  );

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final ring = math.min(220.0, MediaQuery.sizeOf(context).width * 0.56);
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: 'Sleep timer',
      child: Container(
        key: const ValueKey('sleep-timer-sheet'),
        width: double.infinity,
        padding: EdgeInsets.fromLTRB(22, 12, 22, 18 + bottom),
        decoration: const BoxDecoration(
          borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1C1E52), Color(0xFF100F33)],
          ),
          border: Border(top: BorderSide(color: MixerTheme.panelBorder)),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  CupertinoButton(
                    key: const ValueKey('dismiss-sleep-timer'),
                    padding: EdgeInsets.zero,
                    minSize: 44,
                    onPressed: () => Navigator.pop(context),
                    child: Text(
                      'Cancel',
                      style: _type(16, color: MixerTheme.muted),
                    ),
                  ),
                  const Spacer(),
                  Container(
                    width: 40,
                    height: 5,
                    decoration: BoxDecoration(
                      color: const Color(0x33FFFFFF),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const Spacer(),
                  const SizedBox(width: 56),
                ],
              ),
              const SizedBox(height: 8),
              _TimerRing(size: ring, minutes: _minutes),
              const SizedBox(height: 20),
              Semantics(
                header: true,
                child: Text(
                  'Sleep timer',
                  style: _type(22, weight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Sounds fade out, then stop.',
                textAlign: TextAlign.center,
                style: _type(15, color: MixerTheme.muted),
              ),
              const SizedBox(height: 22),
              Container(
                padding: const EdgeInsets.all(5),
                decoration: pillDecoration(radius: 100),
                child: Row(
                  children: [
                    for (final minutes in SleepTimerSheet.choices)
                      Expanded(
                        child: Semantics(
                          selected: minutes == _minutes,
                          button: true,
                          label: '$minutes minutes',
                          excludeSemantics: true,
                          child: CupertinoButton(
                            key: ValueKey('sleep-timer-$minutes'),
                            padding: EdgeInsets.zero,
                            minSize: 44,
                            onPressed: () => setState(() => _minutes = minutes),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              height: 44,
                              alignment: Alignment.center,
                              decoration: minutes == _minutes
                                  ? accentDecoration(glow: false)
                                  : null,
                              child: Text(
                                '$minutes',
                                style: _type(
                                  17,
                                  weight: minutes == _minutes
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: minutes == _minutes
                                      ? MixerTheme.onPrimary
                                      : MixerTheme.muted,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              Semantics(
                button: true,
                label: 'Start a $_minutes minute sleep timer',
                excludeSemantics: true,
                child: CupertinoButton(
                  key: const ValueKey('confirm-sleep-timer'),
                  padding: EdgeInsets.zero,
                  minSize: 52,
                  onPressed: () =>
                      Navigator.pop(context, StartSleepTimer(_minutes)),
                  child: Container(
                    height: 54,
                    width: double.infinity,
                    decoration: accentDecoration(),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SanctuaryIcon(
                          SanctuarySymbol.play,
                          size: 18,
                          color: MixerTheme.onPrimary,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'Start timer',
                          style: _type(
                            17,
                            weight: FontWeight.w600,
                            color: MixerTheme.onPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (widget.running) ...[
                const SizedBox(height: 12),
                CupertinoButton(
                  key: const ValueKey('turn-off-sleep-timer'),
                  padding: EdgeInsets.zero,
                  minSize: 50,
                  onPressed: () =>
                      Navigator.pop(context, const TurnOffSleepTimer()),
                  child: Container(
                    height: 50,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(100),
                      border: Border.all(color: MixerTheme.selectedBorder),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      'Turn off timer',
                      style: _type(16, weight: FontWeight.w500),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _TimerRing extends StatelessWidget {
  const _TimerRing({required this.size, required this.minutes});
  final double size;
  final int minutes;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: Stack(
      alignment: Alignment.center,
      children: [
        // Soft violet halo behind the ring.
        Container(
          width: size * 0.86,
          height: size * 0.86,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Color(0x555B5EF0),
                blurRadius: 46,
                spreadRadius: 4,
              ),
            ],
          ),
        ),
        TweenAnimationBuilder<double>(
          tween: Tween(end: minutes / 90),
          duration: MediaQuery.maybeDisableAnimationsOf(context) ?? false
              ? Duration.zero
              : const Duration(milliseconds: 380),
          curve: Curves.easeOutCubic,
          builder: (context, value, _) => CustomPaint(
            size: Size.square(size),
            painter: _RingPainter(value),
          ),
        ),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SanctuaryIcon(
              SanctuarySymbol.moon,
              size: 26,
              color: MixerTheme.mintLight,
            ),
            const SizedBox(height: 4),
            Text(
              '$minutes',
              key: const ValueKey('sleep-timer-minutes'),
              style: const TextStyle(
                fontFamily: MixerTheme.font,
                fontSize: 56,
                height: 1,
                fontWeight: FontWeight.w600,
                color: MixerTheme.text,
                decoration: TextDecoration.none,
              ),
            ),
            const SizedBox(height: 2),
            const Text(
              'min',
              style: TextStyle(
                fontFamily: MixerTheme.font,
                fontSize: 17,
                color: MixerTheme.muted,
                decoration: TextDecoration.none,
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.progress);
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2 - 8;
    final rect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..color = const Color(0x33A9ABFF),
    );
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * progress.clamp(0.0, 1.0),
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round
        ..shader = const SweepGradient(
          startAngle: -math.pi / 2,
          endAngle: math.pi * 1.5,
          colors: [MixerTheme.primary, MixerTheme.mint, MixerTheme.primary],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

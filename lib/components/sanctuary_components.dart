import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:relax_mindfulness/theme/mixer_theme.dart';
import 'package:relax_mindfulness/components/sanctuary_icon.dart';

abstract final class SanctuaryPalette {
  static const forest = Color(0xFF001A15);
  static const forestSurface = Color(0xFF062B23);
  // Accent follows the shared lavender system.
  static const mint = MixerTheme.mint;
  static const mintLight = MixerTheme.mintLight;
  static const cream = Color(0xFFF7F8EB);
  static const sage = Color(0xFFBED2CA);
  static const navy = MixerTheme.background;
  static const navySurface = MixerTheme.surface;
  static const navyActive = MixerTheme.surfaceActive;
  static const navyControl = MixerTheme.control;
  static const gold = Color(0xFFF5C96D);
  static const lavender = Color(0xFFABB4E3);
  static const mist = Color(0xFFB9C5DD);
}

/// Uses the same 823px reference canvas as the existing Sounds screen.
/// Small copy keeps a readable floor; card heights remain content-driven.
class SanctuaryMetrics {
  SanctuaryMetrics(double width)
    : scale = (width / MixerTheme.maxWidth).clamp(0.38, 1.0).toDouble();

  final double scale;
  double space(double value) => value * scale;
  double font(double value, {double min = 11}) =>
      math.max(min, value * math.max(0.53, scale));

  TextStyle sans(
    double size, {
    Color color = SanctuaryPalette.cream,
    FontWeight weight = FontWeight.w400,
    double height = 1.3,
    double tracking = 0,
    double min = 11,
  }) => TextStyle(
    fontFamily: MixerTheme.font,
    fontSize: font(size, min: min),
    color: color,
    fontWeight: weight,
    height: height,
    letterSpacing: tracking * scale,
    decoration: TextDecoration.none,
  );

  /// Display headings. The app now uses one clean sans family everywhere;
  /// sizes are scaled for its larger letters.
  TextStyle serif(double size, {double min = 19}) => TextStyle(
    fontFamily: MixerTheme.font,
    fontSize: font(size * 0.78, min: min * 0.85),
    fontWeight: FontWeight.w700,
    height: 1.12,
    letterSpacing: -0.4 * scale,
    color: SanctuaryPalette.cream,
    decoration: TextDecoration.none,
  );
}

/// One static, bundled Sleep background for every full page and player.
/// Keep it outside scroll views and isolate its paint from changing controls.
class SanctuaryBackground extends StatelessWidget {
  const SanctuaryBackground({required this.child, super.key});

  static const asset = 'assets/images/sleep/night_sky.webp';
  static const referenceHeight = 620.0;
  static const hillsHeight = 520.0;

  final Widget child;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: MixerTheme.background,
    child: LayoutBuilder(
      builder: (context, constraints) {
        final width = math.min(constraints.maxWidth, MixerTheme.maxWidth);
        final metrics = SanctuaryMetrics(width);
        return Stack(
          fit: StackFit.expand,
          children: [
            Positioned(
              top: 0,
              left: (constraints.maxWidth - width) / 2,
              width: width,
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: SanctuaryBackdrop(
                    asset: asset,
                    color: MixerTheme.background,
                    height: metrics.space(referenceHeight),
                  ),
                ),
              ),
            ),
            // A deep indigo wash over the sky, then soft drawn hills at the
            // foot of the page. Both are static and never take touches.
            const Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x664B3BE0),
                        Color(0x40302099),
                        Color(0x66281A9A),
                      ],
                      stops: [0, 0.55, 1],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: (constraints.maxWidth - width) / 2,
              width: width,
              bottom: 0,
              height: metrics.space(hillsHeight),
              child: const IgnorePointer(
                child: RepaintBoundary(
                  child: CustomPaint(painter: SanctuaryHillsPainter()),
                ),
              ),
            ),
            child,
          ],
        );
      },
    ),
  );
}

/// Layered hill silhouettes with a few pines, drawn in code so they stay
/// sharp at any size and add no image files.
class SanctuaryHillsPainter extends CustomPainter {
  const SanctuaryHillsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    Path ridge(List<double> ys) {
      final path = Path()..moveTo(0, h);
      final step = w / (ys.length - 1);
      path.lineTo(0, h * ys.first);
      for (var i = 1; i < ys.length; i++) {
        final x0 = step * (i - 1), x1 = step * i;
        path.cubicTo(
          x0 + step / 2,
          h * ys[i - 1],
          x1 - step / 2,
          h * ys[i],
          x1,
          h * ys[i],
        );
      }
      return path
        ..lineTo(w, h)
        ..close();
    }

    void pines(Paint paint, List<(double, double, double)> trees) {
      for (final (x, base, tall) in trees) {
        final cx = w * x, by = h * base, th = h * tall;
        canvas.drawPath(
          Path()
            ..moveTo(cx, by - th)
            ..lineTo(cx + th * 0.22, by)
            ..lineTo(cx - th * 0.22, by)
            ..close(),
          paint,
        );
      }
    }

    // Two soft ribbons of violet light flowing behind the hills.
    for (final (y, alpha, lift) in const [
      (0.30, 0x55, 0.10),
      (0.40, 0x33, -0.08),
    ]) {
      final band = Path()
        ..moveTo(0, h * (y + 0.12))
        ..cubicTo(w * 0.3, h * (y - lift), w * 0.6, h * (y + 0.16), w, h * y)
        ..lineTo(w, h * (y + 0.10))
        ..cubicTo(
          w * 0.6,
          h * (y + 0.26),
          w * 0.3,
          h * (y + 0.04 - lift),
          0,
          h * (y + 0.22),
        )
        ..close();
      canvas.drawPath(
        band,
        Paint()
          ..shader = LinearGradient(
            colors: [
              Color.fromARGB(0, 120, 110, 255),
              Color.fromARGB(alpha, 130, 110, 255),
              Color.fromARGB(alpha ~/ 2, 90, 140, 255),
            ],
          ).createShader(Offset.zero & size)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
    }

    final far = Paint()..color = const Color(0x2E6A5CFF);
    final mid = Paint()..color = const Color(0x4D2A2275);
    final near = Paint()..color = const Color(0xCC0C0B2E);
    canvas.drawPath(ridge([0.42, 0.30, 0.46, 0.26, 0.40, 0.34, 0.48]), far);
    canvas.drawPath(ridge([0.62, 0.52, 0.60, 0.48, 0.58, 0.50]), mid);
    pines(mid, [(0.08, 0.6, 0.16), (0.12, 0.61, 0.11), (0.86, 0.56, 0.17)]);
    canvas.drawPath(ridge([0.82, 0.74, 0.80, 0.72, 0.78]), near);
    pines(near, [
      (0.04, 0.82, 0.22),
      (0.09, 0.81, 0.15),
      (0.91, 0.77, 0.24),
      (0.96, 0.78, 0.16),
    ]);
  }

  @override
  bool shouldRepaint(SanctuaryHillsPainter oldDelegate) => false;
}

/// Preserve Cupertino navigation, safe areas and scrolling while exposing the
/// same pinned backdrop behind each route. Navigation bars remain matte.
class SanctuaryPageScaffold extends StatelessWidget {
  const SanctuaryPageScaffold({
    required this.child,
    this.navigationBar,
    super.key,
  });

  final Widget child;
  final ObstructingPreferredSizeWidget? navigationBar;

  @override
  Widget build(BuildContext context) => SanctuaryBackground(
    child: CupertinoPageScaffold(
      backgroundColor: CupertinoColors.transparent,
      navigationBar: navigationBar,
      child: child,
    ),
  );
}

class SanctuaryBackdrop extends StatelessWidget {
  const SanctuaryBackdrop({
    required this.asset,
    required this.color,
    required this.height,
    this.darkenLeft = false,
    super.key,
  });

  final String asset;
  final Color color;
  final double height;
  final bool darkenLeft;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: Stack(
      fit: StackFit.expand,
      children: [
        // End the image inside the fade. If both end on the same fractional
        // pixel, antialiasing shows a bright line across the background.
        Padding(
          padding: const EdgeInsets.only(bottom: 1),
          child: Image.asset(
            asset,
            fit: BoxFit.cover,
            alignment: Alignment.topCenter,
            excludeFromSemantics: true,
          ),
        ),
        if (darkenLeft)
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0x66001914), Colors.transparent],
                stops: [0, 0.8],
              ),
            ),
          ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [color.withOpacity(0), color.withOpacity(0.12), color],
              stops: const [0, 0.5, 1],
            ),
          ),
        ),
      ],
    ),
  );
}

class SanctuaryPillButton extends StatelessWidget {
  const SanctuaryPillButton({
    required this.label,
    required this.onPressed,
    required this.metrics,
    this.icon,
    this.trailingIcon,
    this.symbol,
    this.glow = false,
    this.gold = false,
    this.quiet = false,
    this.semanticLabel,
    this.buttonKey,
    super.key,
  });

  final String label;
  final VoidCallback onPressed;
  final SanctuaryMetrics metrics;
  final IconData? icon, trailingIcon;
  final SanctuarySymbol? symbol;
  final bool gold, quiet, glow;
  final String? semanticLabel;
  final Key? buttonKey;

  @override
  Widget build(BuildContext context) {
    final color = gold ? SanctuaryPalette.gold : MixerTheme.primary;
    final foreground = quiet ? SanctuaryPalette.cream : MixerTheme.onPrimary;
    return Semantics(
      label: semanticLabel ?? label,
      button: true,
      onTap: onPressed,
      excludeSemantics: true,
      child: CupertinoButton(
        key: buttonKey,
        padding: EdgeInsets.zero,
        minSize: 44,
        onPressed: onPressed,
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: metrics.space(gold ? 30 : 26),
            vertical: metrics.space(11),
          ),
          decoration: quiet || gold
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(100),
                  color: quiet ? MixerTheme.softControl : color,
                )
              : accentDecoration(),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (symbol != null || icon != null) ...[
                if (symbol != null)
                  SanctuaryIcon(
                    symbol!,
                    size: metrics.font(23, min: 14),
                    color: foreground,
                  )
                else
                  Icon(
                    icon,
                    size: metrics.font(23, min: 14),
                    color: foreground,
                  ),
                SizedBox(width: metrics.space(9)),
              ],
              Text(
                label,
                style: metrics.sans(
                  21,
                  min: 12,
                  weight: FontWeight.w600,
                  color: foreground,
                  height: 1.2,
                ),
              ),
              if (trailingIcon != null) ...[
                SizedBox(width: metrics.space(14)),
                Icon(
                  trailingIcon,
                  size: metrics.font(22, min: 13),
                  color: foreground,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class SleepSectionHeading extends StatelessWidget {
  const SleepSectionHeading(
    this.title, {
    required this.metrics,
    this.action,
    this.onAction,
    this.actionKey,
    super.key,
  });

  final String title;
  final SanctuaryMetrics metrics;
  final String? action;
  final VoidCallback? onAction;
  final Key? actionKey;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          title,
          style: metrics.sans(
            25,
            min: 15,
            weight: FontWeight.w700,
            tracking: -0.5,
          ),
        ),
      ),
      if (action != null)
        CupertinoButton(
          key: actionKey,
          padding: EdgeInsets.only(left: metrics.space(12)),
          minSize: 44,
          onPressed: onAction,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                action!,
                style: metrics.sans(
                  19,
                  min: 11.5,
                  color: SanctuaryPalette.mist,
                ),
              ),
              SanctuaryIcon(
                SanctuarySymbol.chevronRight,
                size: metrics.font(18, min: 11),
                color: SanctuaryPalette.mist,
              ),
            ],
          ),
        ),
    ],
  );
}

BoxDecoration sleepSurface({double radius = 26, bool glow = false}) =>
    panelDecoration(radius: radius, selected: glow);

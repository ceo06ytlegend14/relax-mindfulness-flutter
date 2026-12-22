import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Sleep's approved soft midnight-blue palette, shared by every app page.
/// Keep outlines for inputs/focus/state, not as default card decoration.
abstract final class MixerTheme {
  static const background = Color(0xFF02132C);
  static const surface = Color(0xFF122945);
  // Content cards: transparent so items sit directly on the sky.
  static const card = Color(0x00000000);
  // Hairline that separates card-less list rows.
  static const divider = Color(0x17FFFFFF);
  static const surfaceActive = Color(0xFF193853);
  static const action = Color(0xFF0D223C);
  static const quiet = Color(0xFF0A1D34);
  static const control = Color(0xFF223F5C);
  static const navigation = Color(0xED122945);
  static const navigationSelected = Color(0xFF2A4664);
  static const primary = Color(0xFF8CE7D0);
  static const onPrimary = Color(0xFF002B26);
  static const heading = Color(0xFFB9C5DD);
  static const mint = Color(0xFF43E9CD);
  static const mintLight = Color(0xFF9AFFE6);
  static const text = Color(0xFFF5FAFA);
  static const muted = Color(0xFFB9C5DD);
  static const border = Color(0xFF304B68);
  static const font = 'MixerSans';
  static const maxWidth = 823.0;
}

class MixerMetrics {
  MixerMetrics(double width)
    : scale = (width / MixerTheme.maxWidth).clamp(0.38, 1.0).toDouble();

  final double scale;
  double get typeScale => math.max(scale, 0.53);
  double space(double value) => value * scale;
  double font(double value) => value * typeScale;

  TextStyle text(
    double size, {
    Color color = MixerTheme.text,
    FontWeight weight = FontWeight.w400,
    double? height,
    double? tracking,
  }) => TextStyle(
    fontFamily: MixerTheme.font,
    fontSize: font(size),
    fontWeight: weight,
    color: color,
    height: height ?? 1.2,
    letterSpacing: tracking,
    decoration: TextDecoration.none,
  );
}

class MixerSurface extends StatelessWidget {
  const MixerSurface({
    required this.child,
    required this.metrics,
    this.active = false,
    this.radius = 26,
    this.padding = EdgeInsets.zero,
    this.divided = false,
    super.key,
  });

  final Widget child;
  final MixerMetrics metrics;
  final bool active;
  final double radius;
  final EdgeInsetsGeometry padding;

  /// Draws a hairline under the row, for lists without card backgrounds.
  final bool divided;

  @override
  Widget build(BuildContext context) {
    // Without a card behind it, content lines up with the section headings.
    final inset = padding
        .resolve(Directionality.maybeOf(context) ?? TextDirection.ltr)
        .copyWith(left: 0, right: 0);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: MixerTheme.card,
        border: divided
            ? const Border(bottom: BorderSide(color: MixerTheme.divider))
            : null,
      ),
      child: Padding(padding: inset, child: child),
    );
  }
}

class MixerSectionHeading extends StatelessWidget {
  const MixerSectionHeading(this.label, {required this.metrics, super.key});
  final String label;
  final MixerMetrics metrics;

  @override
  Widget build(BuildContext context) => Text(
    label,
    style: metrics.text(
      17,
      color: MixerTheme.heading,
      weight: FontWeight.w600,
      tracking: 2.5 * metrics.scale,
    ),
  );
}

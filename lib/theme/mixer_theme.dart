import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Sleep's approved soft midnight-blue palette, shared by every app page.
/// Keep outlines for inputs/focus/state, not as default card decoration.
abstract final class MixerTheme {
  static const background = Color(0xFF02132C);
  static const surface = Color(0xFF122945);
  // Panel system: slate panels with a soft hairline border.
  static const card = Color(0xF0111A2B);
  static const cardActive = Color(0xFF1B2538);
  static const panelBorder = Color(0x14FFFFFF);
  static const selectedBorder = Color(0x8CC9CCFF);
  static const pill = Color(0xFF0E1522);
  static const divider = Color(0x0FFFFFFF);
  static const surfaceActive = Color(0xFF193853);
  static const action = Color(0xFF0D223C);
  static const quiet = Color(0xFF0A1D34);
  static const control = Color(0xFF223F5C);
  static const navigation = Color(0xED122945);
  static const navigationSelected = Color(0xFF2A4664);
  // Soft lavender accent for buttons, sliders, switches and highlights.
  static const primary = Color(0xFFC9CCFF);
  static const onPrimary = Color(0xFF0B1220);
  static const heading = Color(0xFFB9C5DD);
  static const mint = Color(0xFFB9BEFF);
  static const mintLight = Color(0xFFD9DCFF);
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
    super.key,
  });

  final Widget child;
  final MixerMetrics metrics;
  final bool active;
  final double radius;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: panelDecoration(
      radius: radius * metrics.scale,
      selected: active,
    ),
    child: Padding(padding: padding, child: child),
  );
}

/// A slate panel with a soft hairline; selected panels get a lavender edge.
BoxDecoration panelDecoration({double radius = 22, bool selected = false}) =>
    BoxDecoration(
      color: selected ? MixerTheme.cardActive : MixerTheme.card,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: selected ? MixerTheme.selectedBorder : MixerTheme.panelBorder,
      ),
    );

/// A pill in a selector row; the chosen pill is lighter with a lavender edge.
BoxDecoration pillDecoration({double radius = 14, bool selected = false}) =>
    BoxDecoration(
      color: selected ? MixerTheme.cardActive : MixerTheme.pill,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: selected ? MixerTheme.selectedBorder : MixerTheme.panelBorder,
      ),
    );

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

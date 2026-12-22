import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Sleep's approved soft midnight-blue palette, shared by every app page.
/// Keep outlines for inputs/focus/state, not as default card decoration.
abstract final class MixerTheme {
  static const background = Color(0xFF02132C);
  static const surface = Color(0xFF122945);
  // Panel system: slate panels with a soft hairline border.
  static const card = Color(0xD9151A3E);
  static const cardActive = Color(0xFF20245A);
  static const panelBorder = Color(0x1FA9ACFF);
  static const selectedBorder = Color(0xB38C8FFF);
  static const pill = Color(0xCC12163A);
  static const divider = Color(0x0FFFFFFF);
  static const surfaceActive = Color(0xFF193853);
  static const action = Color(0xFF0D223C);
  static const quiet = Color(0xFF0A1D34);
  static const control = Color(0xFF223F5C);
  static const navigation = Color(0xEB16173F);
  static const navigationSelected = Color(0xFF2B2D66);

  /// Round icon buttons and quiet pills in the violet look. The pinned
  /// [control] colour stays for the shared HTML preview palette.
  static const softControl = Color(0xFF2B2D66);
  // Soft lavender accent for buttons, sliders, switches and highlights.
  static const primary = Color(0xFF5B5EF0);
  static const onPrimary = Color(0xFFFFFFFF);
  static const heading = Color(0xFFB9C5DD);
  static const primaryDeep = Color(0xFF7A4DE8);
  static const primaryGlow = Color(0x665B5EF0);
  static const mint = Color(0xFFA9ABFF);
  static const mintLight = Color(0xFFCDCEFF);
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

/// An indigo panel with a soft hairline; selected panels get a violet edge.
BoxDecoration panelDecoration({double radius = 22, bool selected = false}) =>
    BoxDecoration(
      color: selected ? MixerTheme.cardActive : MixerTheme.card,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: selected ? MixerTheme.selectedBorder : MixerTheme.panelBorder,
      ),
    );

/// The main call-to-action: a blue-violet gradient with a soft glow beneath.
/// White text keeps at least 4.5:1 contrast across the whole gradient.
BoxDecoration accentDecoration({double radius = 100, bool glow = true}) =>
    BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      gradient: const LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [MixerTheme.primary, MixerTheme.primaryDeep],
      ),
      boxShadow: glow
          ? const [
              BoxShadow(
                color: MixerTheme.primaryGlow,
                blurRadius: 22,
                offset: Offset(0, 6),
              ),
            ]
          : null,
    );

/// A pill in a selector row; the chosen pill is filled with the violet accent.
/// Put [MixerTheme.onPrimary] content on a selected pill.
BoxDecoration pillDecoration({double radius = 14, bool selected = false}) =>
    BoxDecoration(
      color: selected ? MixerTheme.primary : MixerTheme.pill,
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

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:relax_mindfulness/components/sanctuary_components.dart';
import 'package:relax_mindfulness/components/wellbeing_components.dart';
import 'package:relax_mindfulness/theme/mixer_theme.dart';

void expectMatte(BoxDecoration decoration) {
  expect(decoration.color, isNotNull);
  expect(decoration.borderRadius, isNotNull);
  expect(decoration.border, isNull);
  expect(decoration.gradient, isNull);
  expect(decoration.boxShadow, isNull);
}

/// The shared panel style: indigo fill, rounded, soft hairline, no glow.
void expectPanel(BoxDecoration decoration, {bool selected = false}) {
  expect(decoration.color, selected ? MixerTheme.cardActive : MixerTheme.card);
  expect(decoration.borderRadius, isNotNull);
  expect(
    decoration.border,
    Border.all(
      color: selected ? MixerTheme.selectedBorder : MixerTheme.panelBorder,
    ),
  );
  expect(decoration.gradient, isNull);
  expect(decoration.boxShadow, isNull);
}

void main() {
  test(
    'Sleep panels are indigo with a hairline; emphasis adds a violet edge',
    () {
      final ordinary = sleepSurface();
      final emphasized = sleepSurface(glow: true);
      expectPanel(ordinary);
      expectPanel(emphasized, selected: true);
    },
  );

  test('selector pills fill with the accent only when chosen', () {
    final idle = pillDecoration();
    final chosen = pillDecoration(selected: true);
    expect(idle.color, MixerTheme.pill);
    expect(idle.border, Border.all(color: MixerTheme.panelBorder));
    expect(chosen.color, MixerTheme.primary);
    expect(chosen.border, Border.all(color: MixerTheme.selectedBorder));
    for (final pill in [idle, chosen]) {
      expect(pill.gradient, isNull);
      expect(pill.boxShadow, isNull);
    }
  });

  testWidgets('the shared background draws static hills that ignore touch', (
    tester,
  ) async {
    await tester.pumpWidget(
      const CupertinoApp(home: SanctuaryBackground(child: SizedBox.expand())),
    );
    final hills = find.byWidgetPredicate(
      (widget) =>
          widget is CustomPaint && widget.painter is SanctuaryHillsPainter,
    );
    expect(hills, findsOneWidget);
    expect(
      find.ancestor(of: hills, matching: find.byType(IgnorePointer)),
      findsWidgets,
    );
    const painter = SanctuaryHillsPainter();
    expect(painter.shouldRepaint(const SanctuaryHillsPainter()), isFalse);
    expect(
      tester.getRect(hills).bottom,
      tester.getSize(find.byType(SanctuaryBackground)).height,
    );
    expect(tester.takeException(), isNull);
  });

  test('shared solid-fill text pairs retain at least 4.5 to 1 contrast', () {
    for (final pair in [
      (MixerTheme.onPrimary, MixerTheme.primary),
      (MixerTheme.muted, MixerTheme.surface),
      (MixerTheme.text, MixerTheme.action),
      (SanctuaryPalette.cream, SanctuaryPalette.navyControl),
      (SanctuaryPalette.cream, MixerTheme.softControl),
      (MixerTheme.onPrimary, MixerTheme.primaryDeep),
      (SanctuaryPalette.mist, SanctuaryPalette.navySurface),
    ]) {
      final a = pair.$1.computeLuminance();
      final b = pair.$2.computeLuminance();
      final lighter = a > b ? a : b;
      final darker = a > b ? b : a;
      expect((lighter + 0.05) / (darker + 0.05), greaterThanOrEqualTo(4.5));
    }
  });

  testWidgets('shared mixer surfaces are panels in both selection states', (
    tester,
  ) async {
    final metrics = MixerMetrics(390);
    await tester.pumpWidget(
      CupertinoApp(
        home: Column(
          children: [
            MixerSurface(
              metrics: metrics,
              child: const SizedBox(width: 100, height: 50),
            ),
            MixerSurface(
              metrics: metrics,
              active: true,
              padding: const EdgeInsets.all(20),
              child: const SizedBox(width: 100, height: 50),
            ),
            MixerSectionHeading('YOUR SOUNDS', metrics: metrics),
          ],
        ),
      ),
    );
    final colors = <Color?>[];
    for (final surface in find.byType(MixerSurface).evaluate()) {
      final decoration =
          tester
                  .widget<DecoratedBox>(
                    find
                        .descendant(
                          of: find.byWidget(surface.widget),
                          matching: find.byType(DecoratedBox),
                        )
                        .first,
                  )
                  .decoration
              as BoxDecoration;
      colors.add(decoration.color);
      expectPanel(decoration, selected: colors.length == 2);
    }
    expect(colors, [MixerTheme.card, MixerTheme.cardActive]);
    // Panels keep their inner padding so content sits inside the border.
    final inset = tester.widget<Padding>(
      find
          .descendant(
            of: find.byType(MixerSurface).last,
            matching: find.byType(Padding),
          )
          .first,
    );
    expect(inset.padding, const EdgeInsets.all(20));
    expect(
      find.descendant(
        of: find.byType(MixerSectionHeading),
        matching: find.byType(DecoratedBox),
      ),
      findsNothing,
      reason: 'Section labels no longer draw a trailing divider',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'main pills glow with the violet gradient; quiet and gold stay flat',
    (tester) async {
      final metrics = SanctuaryMetrics(390);
      await tester.pumpWidget(
        CupertinoApp(
          home: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final variant in ['primary', 'glow', 'quiet', 'gold'])
                  SanctuaryPillButton(
                    buttonKey: ValueKey('pill-$variant'),
                    label: variant,
                    metrics: metrics,
                    glow: variant == 'glow',
                    quiet: variant == 'quiet',
                    gold: variant == 'gold',
                    onPressed: () {},
                  ),
              ],
            ),
          ),
        ),
      );
      for (final variant in ['primary', 'glow', 'quiet', 'gold']) {
        final button = find.byKey(ValueKey('pill-$variant'));
        final skin =
            tester
                    .widget<Container>(
                      find
                          .descendant(
                            of: button,
                            matching: find.byWidgetPredicate(
                              (widget) =>
                                  widget is Container &&
                                  widget.decoration is BoxDecoration,
                            ),
                          )
                          .first,
                    )
                    .decoration!
                as BoxDecoration;
        if (variant == 'quiet' || variant == 'gold') {
          expectMatte(skin);
        } else {
          expect(skin.gradient, isNotNull);
          expect(skin.boxShadow, isNotEmpty);
          expect(skin.border, isNull);
        }
        expect(tester.getSize(button).height, greaterThanOrEqualTo(44));
        expect(tester.getSize(button).width, greaterThanOrEqualTo(44));
      }
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'wellbeing panels are borderless without flattening activity cues',
    (tester) async {
      await tester.pumpWidget(
        CupertinoApp(
          home: WellbeingPage(
            title: 'Your wellbeing',
            scrollKey: const ValueKey('soft-wellbeing-scroll'),
            builder: (context, metrics) => const WellbeingSurface(
              child: PracticeWeek(
                minutes: [
                  MapEntry('Monday', 3),
                  MapEntry('Tuesday', 0),
                  MapEntry('Wednesday', 0),
                  MapEntry('Thursday', 0),
                  MapEntry('Friday', 0),
                  MapEntry('Saturday', 0),
                  MapEntry('Sunday', 0),
                ],
              ),
            ),
          ),
        ),
      );
      final surface =
          tester
                  .widget<Container>(
                    find
                        .descendant(
                          of: find.byType(WellbeingSurface),
                          matching: find.byType(Container),
                        )
                        .first,
                  )
                  .decoration!
              as BoxDecoration;
      expectPanel(surface);
      expect(
        tester
            .widget<CupertinoNavigationBar>(find.byType(CupertinoNavigationBar))
            .border,
        isNull,
      );
      expect(find.text('–'), findsNWidgets(6));
      expect(tester.takeException(), isNull);
    },
  );
}

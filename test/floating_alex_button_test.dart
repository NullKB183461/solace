import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:solace/core/theme/app_palette.dart';
import 'package:solace/features/shell/widgets/alex_companion.dart';
import 'package:solace/features/shell/widgets/floating_alex_button.dart';

Widget _host({
  required SolacePalette palette,
  required VoidCallback onPressed,
  bool reduceMotion = false,
  bool active = true,
}) {
  return MaterialApp(
    theme: ThemeData(extensions: [palette]),
    home: MediaQuery(
      data: MediaQueryData(
        size: const Size(390, 844),
        padding: const EdgeInsets.only(top: 47, bottom: 34),
        disableAnimations: reduceMotion,
      ),
      child: Scaffold(
        body: Stack(
          children: [
            Positioned.fill(
              child: FloatingAlexButton(
                active: active,
                bottomReserved: 34 + 86,
                onPressed: onPressed,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final palette in [SolacePalette.light, SolacePalette.dark]) {
    final name = palette.isDark ? 'Night Sky' : 'Soft Light';

    testWidgets('tapping opens Alex ($name)', (tester) async {
      var opened = 0;
      await tester.pumpWidget(
        _host(palette: palette, onPressed: () => opened++),
      );
      await tester.pump(const Duration(milliseconds: 500));

      await tester.tap(find.byType(AlexCompanion));
      await tester.pump(const Duration(milliseconds: 300));
      expect(opened, 1);
    });
  }

  testWidgets('has a TalkBack label and a 48dp+ target', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _host(palette: SolacePalette.light, onPressed: () {}),
    );
    await tester.pump();

    expect(find.bySemanticsLabel('Talk to Alex'), findsOneWidget);
    final size = tester.getSize(find.byType(AlexCompanion));
    expect(size.width, greaterThanOrEqualTo(48));
    expect(size.height, greaterThanOrEqualTo(48));
    handle.dispose();
  });

  testWidgets('animates continuously when motion is allowed', (tester) async {
    await tester.pumpWidget(
      _host(palette: SolacePalette.light, onPressed: () {}),
    );
    await tester.pump();
    expect(tester.hasRunningAnimations, isTrue);
  });

  testWidgets('stays still with reduced motion', (tester) async {
    await tester.pumpWidget(
      _host(palette: SolacePalette.dark, onPressed: () {}, reduceMotion: true),
    );
    // Would time out if the loop kept running.
    await tester.pumpAndSettle();
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('pauses while hidden', (tester) async {
    await tester.pumpWidget(
      _host(palette: SolacePalette.light, onPressed: () {}, active: false),
    );
    await tester.pumpAndSettle();
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('sits above the reserved navigation area', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _host(palette: SolacePalette.light, onPressed: () {}, active: false),
    );
    await tester.pumpAndSettle();
    final rect = tester.getRect(find.byType(AlexCompanion));
    expect(rect.bottom, lessThanOrEqualTo(844 - (34 + 86)));
    expect(rect.right, lessThanOrEqualTo(390));
    expect(rect.top, greaterThanOrEqualTo(47 + AlexCompanion.overhangTop));
  });
}

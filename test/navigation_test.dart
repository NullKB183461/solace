import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solace/core/routing/app_router.dart';
import 'package:solace/features/shell/nav_cubit.dart';
import 'package:solace/features/shell/widgets/nav_bar.dart';
import 'package:solace/features/shell/widgets/shell_navigation_scope.dart';
import 'package:solace/shared/widgets/soft_sheet.dart';

import 'support/fakes.dart';

/// Android back button / gesture. Returns false when the app would close.
Future<bool> systemBack(WidgetTester tester) async {
  final dynamic app = tester.state(find.byType(WidgetsApp));
  final bool handled = await app.didPopRoute();
  await tester.pumpAndSettle();
  return handled;
}

void main() {
  late NavCubit nav;

  setUp(() => nav = NavCubit());
  tearDown(() => nav.close());

  Widget shell({Widget? body}) => BlocProvider.value(
    value: nav,
    child: MaterialApp(
      theme: testTheme(),
      home: ShellNavigationScope(
        child: Scaffold(
          body:
              body ??
              BlocBuilder<NavCubit, int>(
                builder: (context, i) => Center(child: Text('tab $i')),
              ),
          bottomNavigationBar: BlocBuilder<NavCubit, int>(
            builder: (context, i) => SolaceNavBar(index: i, onSelect: nav.goTo),
          ),
        ),
      ),
    ),
  );

  group('back', () {
    testWidgets('from another tab returns to Home', (tester) async {
      await tester.pumpWidget(shell());
      nav.goTo(NavCubit.mood);
      await tester.pumpAndSettle();

      expect(await systemBack(tester), isTrue);
      expect(nav.state, NavCubit.home);
      expect(find.text('tab 0'), findsOneWidget);
    });

    testWidgets('on Home leaves the app as usual', (tester) async {
      await tester.pumpWidget(shell());
      expect(await systemBack(tester), isFalse);
      expect(nav.state, NavCubit.home);
    });

    testWidgets('closes an open sheet before changing tab', (tester) async {
      await tester.pumpWidget(
        shell(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showSoftSheet<void>(
                context,
                builder: (_) => const Text('sheet'),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      nav.goTo(NavCubit.journal);
      await tester.pumpAndSettle();
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('sheet'), findsOneWidget);

      await systemBack(tester);
      expect(find.text('sheet'), findsNothing);
      expect(nav.state, NavCubit.journal);

      await systemBack(tester);
      expect(nav.state, NavCubit.home);
    });
  });

  testWidgets('changing tab closes the keyboard of the old tab', (
    tester,
  ) async {
    await tester.pumpWidget(shell(body: const Center(child: TextField())));
    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(FocusManager.instance.primaryFocus?.context?.widget, isNotNull);
    expect(tester.testTextInput.isVisible, isTrue);

    nav.goTo(NavCubit.companion);
    await tester.pump();
    expect(tester.testTextInput.isVisible, isFalse);
  });

  group('no duplicates', () {
    testWidgets('a double tap opens one screen', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () =>
                  AppRouter.push(context, const Scaffold(body: Text('page'))),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.tap(find.text('open'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text('page'), findsOneWidget);

      // One back returns to the start: nothing was stacked twice.
      await systemBack(tester);
      expect(find.text('page'), findsNothing);
      expect(find.text('open'), findsOneWidget);
    });

    testWidgets('a double tap opens one sheet', (tester) async {
      var built = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: testTheme(),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showSoftSheet<void>(
                  context,
                  builder: (_) {
                    built++;
                    return const Text('sheet');
                  },
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.tap(find.text('open'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text('sheet'), findsOneWidget);
      expect(built, greaterThan(0));

      await systemBack(tester);
      expect(find.text('sheet'), findsNothing);
    });
  });

  group('navigation bar', () {
    for (final (width, scale) in [(390.0, 1.0), (320.0, 1.0), (390.0, 2.0)]) {
      testWidgets('fits at ${width}dp, text x$scale, with 48dp targets', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        tester.view.physicalSize = Size(width, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            theme: testTheme(),
            home: Builder(
              builder: (context) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: Scaffold(
                  body: Align(
                    alignment: Alignment.bottomCenter,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: SolaceNavBar(index: 1, onSelect: nav.goTo),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        for (final d in SolaceNavBar.destinations) {
          final size = tester.getSize(find.bySemanticsLabel(d.label));
          expect(size.width, greaterThanOrEqualTo(48), reason: d.label);
          expect(size.height, greaterThanOrEqualTo(48), reason: d.label);
        }
        expect(
          tester.getSemantics(find.bySemanticsLabel('Journal')),
          isSemantics(isSelected: true, isButton: true),
        );

        await tester.tap(find.bySemanticsLabel('Talk'));
        expect(nav.state, NavCubit.companion);
        handle.dispose();
      });
    }
  });
}

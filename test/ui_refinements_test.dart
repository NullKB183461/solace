import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:solace/core/core.dart';
import 'package:solace/data/data.dart';
import 'package:solace/data/local/theme_preference.dart';
import 'package:solace/features/authentication/ui/register_screen.dart';
import 'package:solace/features/journal/cubit/journal_cubit.dart';
import 'package:solace/features/journal/ui/journal_editor_screen.dart';
import 'package:solace/features/journal/ui/journal_list_screen.dart';
import 'package:solace/features/settings/cubit/settings_cubit.dart';
import 'package:solace/features/shell/nav_cubit.dart';
import 'package:solace/features/shell/widgets/nav_bar.dart';
import 'package:solace/features/shell/widgets/tab_pager.dart';
import 'package:solace/features/splash/splash_screen.dart';
import 'package:solace/shared/shared.dart';

import 'support/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('splash and theme', () {
    Future<void> pumpSplash(WidgetTester tester, SolacePalette palette) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: testTheme(palette),
          home: SplashScreen(
            nextBuilder: (_) => const Text('next screen'),
            minDuration: const Duration(milliseconds: 100),
          ),
        ),
      );
      await tester.pump();
    }

    Future<void> finishSplash(WidgetTester tester) async {
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('next screen'), findsOneWidget);
    }

    for (final palette in [SolacePalette.light, SolacePalette.dark]) {
      final name = palette.isDark ? 'dark' : 'light';
      testWidgets('splash uses the $name sky and readable $name text', (
        tester,
      ) async {
        await pumpSplash(tester, palette);
        final sky = tester.widget<Container>(
          find.byKey(const ValueKey('splash-sky')),
        );
        final gradient =
            (sky.decoration! as BoxDecoration).gradient! as LinearGradient;
        // The same sky as the app behind it, so the hand-off has no jump.
        expect(gradient.colors, [palette.skyTop, palette.skyBottom]);
        final title = tester.widget<Text>(find.text('Solace')).style!.color!;
        expect(
          title,
          palette.isDark
              ? SolacePalette.dark.textPrimary
              : SolaceColors.deepOlive,
        );
        // Text stays well clear of the sky behind it.
        expect(_contrast(title, palette.skyBottom), greaterThan(4.5));
        await finishSplash(tester);
      });
    }

    test(
      'the theme starts from this device and every change is kept',
      () async {
        final cloud = _CloudSettings();
        final kept = <ThemeMode>[];
        final cubit = SettingsCubit(
          cloud,
          initialThemeMode: ThemeMode.dark,
          onThemeModeChanged: kept.add,
        );
        expect(cubit.state.themeMode, ThemeMode.dark);

        cubit.setThemeMode(ThemeMode.light);
        cubit.setHidePreviews(true); // not the theme: nothing to keep
        expect(kept, [ThemeMode.light]);

        // Signing in on this device applies the account's choice, which then
        // becomes this device's choice too.
        cloud.values = {'themeMode': 'dark'};
        await cubit.loadForUser();
        expect(cubit.state.themeMode, ThemeMode.dark);
        expect(kept, [ThemeMode.light, ThemeMode.dark]);
        await cubit.close();
      },
    );

    test('the theme is kept on this device and passed to Android', () async {
      SharedPreferences.setMockInitialValues({});
      final calls = <MethodCall>[];
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const channel = MethodChannel('solace/launch_theme');
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      expect(await ThemePreference.load(), ThemeMode.system);
      await ThemePreference.save(ThemeMode.dark);
      expect(await ThemePreference.load(), ThemeMode.dark);
      expect(calls.single.method, 'set');
      expect(calls.single.arguments, {'mode': 'dark'});
      expect(ThemePreference.parse('not a mode'), ThemeMode.system);
    });

    test('saving the theme works where there is no launch screen', () async {
      SharedPreferences.setMockInitialValues({});
      // No handler for the channel, as on iOS or in tests: no error.
      await ThemePreference.save(ThemeMode.light);
      expect(await ThemePreference.load(), ThemeMode.light);
    });
  });

  group('journal Write button', () {
    late FakeJournalRepository repo;
    late JournalDraftStore drafts;
    late JournalCubit cubit;
    late SettingsCubit settings;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      repo = FakeJournalRepository();
      drafts = JournalDraftStore(userId: () => 'u1');
      cubit = JournalCubit(repo, drafts: drafts);
      settings = SettingsCubit(FakeSettingsRepository());
    });
    tearDown(() {
      cubit.close();
      settings.close();
    });

    Future<void> pumpList(WidgetTester tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider.value(value: cubit),
            BlocProvider.value(value: settings),
          ],
          child: MaterialApp(
            theme: testTheme(),
            home: const JournalListScreen(),
          ),
        ),
      );
      await _settle(tester);
    }

    testWidgets('an empty journal has only "Write your first entry"', (
      tester,
    ) async {
      await cubit.load();
      await pumpList(tester);
      expect(find.text('Write your first entry'), findsOneWidget);
      expect(find.text('Write'), findsNothing);
    });

    testWidgets('it appears with the first entry and goes with the last', (
      tester,
    ) async {
      await cubit.load();
      await pumpList(tester);

      await cubit.save(entry(id: 'a', title: 'First words'));
      await _settle(tester);
      expect(find.text('Write'), findsOneWidget);
      expect(find.text('Write your first entry'), findsNothing);

      await cubit.delete('a');
      await _settle(tester);
      expect(find.text('Write'), findsNothing);
      expect(find.text('Write your first entry'), findsOneWidget);
    });

    testWidgets('it opens a new entry', (tester) async {
      repo.saved.add(entry(id: 'a', title: 'Walk'));
      await cubit.load();
      await pumpList(tester);
      await tester.tap(find.text('Write'));
      await _settle(tester);
      expect(find.byType(JournalEditorScreen), findsOneWidget);
    });

    testWidgets('with only an unfinished new entry it stays, so another '
        'fresh entry can still be started', (tester) async {
      await drafts.write(
        JournalDraft(
          key: JournalDraft.newEntryKey,
          title: 'Half a thought',
          content: 'Started on the bus',
          createdAt: DateTime(2026, 12, 8, 8),
          savedAt: DateTime(2026, 12, 8, 8, 5),
        ),
      );
      await cubit.load();
      await pumpList(tester);
      expect(find.text('Half a thought'), findsOneWidget);
      expect(find.text('Write your first entry'), findsNothing);
      expect(find.text('Write'), findsOneWidget);
    });
  });

  group('journal title field', () {
    late JournalCubit cubit;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      cubit = JournalCubit(
        FakeJournalRepository(),
        drafts: JournalDraftStore(userId: () => 'u1'),
      );
    });
    tearDown(() => cubit.close());

    for (final palette in [SolacePalette.light, SolacePalette.dark]) {
      testWidgets('sits in the same glass card as the writing area '
          '(${palette.isDark ? 'dark' : 'light'})', (tester) async {
        tester.view.physicalSize = const Size(400, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          BlocProvider.value(
            value: cubit,
            child: MaterialApp(
              theme: palette.isDark ? AppTheme.dark : AppTheme.light,
              home: const JournalEditorScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final title = find.byKey(const ValueKey('journal-title'));
        final titleCard = find.ancestor(
          of: title,
          matching: find.byType(SoftCard),
        );
        final bodyCard = find.ancestor(
          of: find.text("What's on your mind?"),
          matching: find.byType(SoftCard),
        );
        expect(titleCard, findsOneWidget);
        expect(bodyCard, findsOneWidget);
        final card = tester.widget<SoftCard>(titleCard);
        expect(card.muted, tester.widget<SoftCard>(bodyCard).muted);
        expect(card.borderColor, isNull);

        // Readable on the glass in both themes.
        final style = tester.widget<TextField>(title).style!;
        expect(
          _contrast(
            style.color ?? palette.textPrimary,
            Color.alphaBlend(palette.surfaceMuted, palette.skyBottom),
          ),
          greaterThan(4.5),
        );

        // Tapping the card's edge puts the cursor in the title.
        final edge = tester.getRect(titleCard).topLeft + const Offset(6, 6);
        await tester.tapAt(edge);
        await tester.pump();
        expect(tester.widget<TextField>(title).focusNode!.hasFocus, isTrue);

        // A missing title is flagged on the card itself.
        await tester.tap(find.text('Save'));
        await tester.pump();
        expect(tester.widget<SoftCard>(titleCard).borderColor, isNotNull);
        expect(
          find.text('A title is required to save this entry.'),
          findsOneWidget,
        );
        await tester.pump(const Duration(seconds: 5));
      });
    }
  });

  group('new password guide', () {
    test('the checklist and the validator use the same rules', () {
      expect(Validators.newPassword(''), 'Please choose a password');
      expect(Validators.newPassword('abc123'), 'Use at least 8 characters');
      expect(Validators.newPassword('abcdefgh'), 'Mix letters and numbers');
      expect(Validators.newPassword('abcdefg1'), isNull);
      expect(
        Validators.newPassword('a1' * 2049),
        'Use 4096 characters or fewer',
      );
      for (final p in [
        '',
        'abc',
        'abcdefgh',
        '12345678',
        'abcdefg1',
        'a b c d 1 2!',
      ]) {
        expect(
          PasswordCheck(p).meetsRules,
          Validators.newPassword(p) == null,
          reason: p,
        );
      }
    });

    test('symbols and length are suggestions that raise strength', () {
      expect(PasswordCheck('').strength, 0);
      expect(PasswordCheck('abc').strength, 1);
      expect(PasswordCheck('abcdefgh!!!!').strength, 1, reason: 'no number');
      expect(PasswordCheck('abcdefg1').strength, 2);
      expect(PasswordCheck('abcdefg1!').strength, 3);
      expect(PasswordCheck('abcdefghij12').strength, 3);
      expect(PasswordCheck('abcdefghij1#').strength, 4);
      for (final s in PasswordCheck.exampleSymbols) {
        expect(PasswordCheck('word$s').hasSymbol, isTrue, reason: s);
      }
      expect(PasswordCheck('two words').hasSymbol, isFalse);
      expect(PasswordCheck('café').hasSymbol, isFalse);
    });

    testWidgets('sign-up explains the rules and ticks them off while typing', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      tester.view.physicalSize = const Size(400, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(theme: testTheme(), home: const RegisterScreen()),
      );
      await _settle(tester);
      final password = find.byType(TextFormField).at(2);

      expect(find.text('REQUIRED'), findsNothing);
      await tester.tap(password);
      await _settle(tester);
      expect(find.text('REQUIRED'), findsOneWidget);
      expect(find.text('MAKE IT STRONGER (OPTIONAL)'), findsOneWidget);
      expect(find.textContaining(r'! @ # $ % &'), findsOneWidget);
      expect(
        find.bySemanticsLabel('At least 8 characters, not yet'),
        findsOneWidget,
      );

      await tester.enterText(password, 'sunny day 7');
      await _settle(tester);
      expect(
        find.bySemanticsLabel('At least 8 characters, done'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Letters and numbers, done'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          'Add a symbol, like ! @ # dollar % or &, optional',
        ),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Password strength: Okay'), findsOneWidget);

      await tester.enterText(password, 'sunny day 7!');
      await _settle(tester);
      expect(
        find.bySemanticsLabel('Add a symbol, like ! @ # dollar % or &, done'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Use 12 or more characters, done'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Password strength: Very strong'),
        findsOneWidget,
      );
      // Suggestions never change what was typed.
      expect(
        tester.widget<TextFormField>(password).controller!.text,
        'sunny day 7!',
      );

      // A password missing a rule is still stopped by the same rule.
      await tester.enterText(password, 'sunnydays');
      await tester.tap(find.text('Create account'));
      await _settle(tester);
      expect(find.text('Mix letters and numbers'), findsOneWidget);
      handle.dispose();
    });
  });

  group('swiping between sections', () {
    late NavCubit nav;
    late PageController controller;

    setUp(() {
      nav = NavCubit();
      controller = PageController();
    });
    tearDown(() {
      nav.close();
      controller.dispose();
    });

    Future<void> pumpShell(WidgetTester tester, {bool swipe = true}) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        BlocProvider.value(
          value: nav,
          child: MaterialApp(
            theme: testTheme(),
            home: Scaffold(
              body: Column(
                children: [
                  Expanded(
                    child: TabPager(
                      controller: controller,
                      swipeEnabled: swipe,
                      pages: const [
                        _Section('Home'),
                        _Section('Journal', withText: true),
                        _Section('Mood', withChips: true),
                        _Section('Talk'),
                        _Section('You'),
                      ],
                    ),
                  ),
                  BlocBuilder<NavCubit, int>(
                    builder: (context, i) =>
                        SolaceNavBar(index: i, onSelect: nav.goTo),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> swipe(WidgetTester tester, {required bool left}) async {
      await tester.fling(
        find.byType(PageView),
        Offset(left ? -300 : 300, 0),
        1200,
      );
      await tester.pumpAndSettle();
    }

    int barIndex(WidgetTester tester) =>
        tester.widget<SolaceNavBar>(find.byType(SolaceNavBar)).index;

    testWidgets('left goes to the next section, right to the previous, in '
        'tab order, and the bar follows', (tester) async {
      await pumpShell(tester);
      expect(find.text('Home section'), findsOneWidget);

      const order = ['Journal', 'Mood', 'Talk', 'You'];
      for (var i = 0; i < order.length; i++) {
        await swipe(tester, left: true);
        expect(nav.state, i + 1);
        expect(barIndex(tester), i + 1);
        expect(find.text('${order[i]} section'), findsOneWidget);
      }
      // Nothing after the last section.
      await swipe(tester, left: true);
      expect(nav.state, NavCubit.profile);

      await swipe(tester, left: false);
      expect(nav.state, NavCubit.companion);
      expect(barIndex(tester), NavCubit.companion);
      expect(find.text('Talk section'), findsOneWidget);
    });

    testWidgets('nothing before Home', (tester) async {
      await pumpShell(tester);
      await swipe(tester, left: false);
      expect(nav.state, NavCubit.home);
      expect(find.text('Home section'), findsOneWidget);
    });

    testWidgets('tapping the bar goes straight to that section', (
      tester,
    ) async {
      await pumpShell(tester);
      await tester.tap(find.byIcon(Icons.person_rounded));
      await tester.pumpAndSettle();
      expect(nav.state, NavCubit.profile);
      expect(controller.page, NavCubit.profile);
      expect(find.text('You section'), findsOneWidget);
      // Sections in between were never built on the way.
      expect(find.text('Mood section', skipOffstage: false), findsNothing);
    });

    testWidgets('back, notifications and shortcuts move it too', (
      tester,
    ) async {
      await pumpShell(tester);
      nav.goTo(NavCubit.companion);
      await tester.pumpAndSettle();
      expect(find.text('Talk section'), findsOneWidget);
      nav.goTo(NavCubit.home);
      await tester.pumpAndSettle();
      expect(find.text('Home section'), findsOneWidget);
    });

    testWidgets('each section keeps its state', (tester) async {
      await pumpShell(tester);
      await tester.tap(find.text('Count Home'));
      await tester.tap(find.text('Count Home'));
      await tester.pump();
      expect(find.text('Home count 2'), findsOneWidget);

      await swipe(tester, left: true);
      await tester.enterText(find.byType(TextField), 'half a thought');
      await tester.pump();
      await swipe(tester, left: true); // Mood
      await swipe(tester, left: false); // Journal
      expect(find.text('half a thought'), findsOneWidget);
      await swipe(tester, left: false); // Home
      expect(find.text('Home count 2'), findsOneWidget);
    });

    testWidgets('vertical scrolling stays vertical', (tester) async {
      await pumpShell(tester);
      await tester.drag(find.text('Home row 3'), const Offset(-30, -400));
      await tester.pumpAndSettle();
      expect(nav.state, NavCubit.home);
      expect(find.text('Home row 0'), findsNothing); // scrolled away
    });

    testWidgets('a horizontal list inside a section scrolls itself', (
      tester,
    ) async {
      await pumpShell(tester);
      nav.goTo(NavCubit.mood);
      await tester.pumpAndSettle();
      final first = tester.getTopLeft(find.text('Chip 3'));
      await tester.drag(find.text('Chip 1'), const Offset(-250, 0));
      await tester.pumpAndSettle();
      expect(nav.state, NavCubit.mood);
      expect(tester.getTopLeft(find.text('Chip 3')).dx, lessThan(first.dx));
    });

    testWidgets('no swiping while it is turned off (keyboard open)', (
      tester,
    ) async {
      await pumpShell(tester, swipe: false);
      await swipe(tester, left: true);
      expect(nav.state, NavCubit.home);
      // The bar still works.
      await tester.tap(find.byIcon(Icons.menu_book_rounded));
      await tester.pumpAndSettle();
      expect(nav.state, NavCubit.journal);
      expect(find.text('Journal section'), findsOneWidget);
    });
  });
}

/// WCAG contrast ratio between two opaque colours.
double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

class _CloudSettings implements SettingsRepository {
  Map<String, Object?>? values;

  @override
  Future<Map<String, Object?>?> load() async => values;

  @override
  Future<void> save(Map<String, Object?> values) async {}
}

/// A stand-in section: a heading, a counter, a long vertical list, and
/// optionally a text field or a horizontal chip row.
class _Section extends StatefulWidget {
  const _Section(this.name, {this.withText = false, this.withChips = false});

  final String name;
  final bool withText;
  final bool withChips;

  @override
  State<_Section> createState() => _SectionState();
}

class _SectionState extends State<_Section> {
  int _count = 0;

  @override
  Widget build(BuildContext context) {
    final name = widget.name;
    return Column(
      children: [
        Text('$name section'),
        TextButton(
          onPressed: () => setState(() => _count++),
          child: Text('Count $name'),
        ),
        Text('$name count $_count'),
        if (widget.withText) const TextField(),
        if (widget.withChips)
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (var i = 0; i < 12; i++)
                  SizedBox(width: 90, child: Text('Chip $i')),
              ],
            ),
          ),
        Expanded(
          child: ListView(
            children: [
              for (var i = 0; i < 40; i++)
                SizedBox(height: 48, child: Text('$name row $i')),
            ],
          ),
        ),
      ],
    );
  }
}

/// Lets entrance animations finish on screens that also have endless
/// ambient motion (where pumpAndSettle would never return).
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
}

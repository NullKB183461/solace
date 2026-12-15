import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:solace/core/core.dart';
import 'package:solace/data/data.dart';
import 'package:solace/features/ai_companion/cubit/chat_cubit.dart';
import 'package:solace/features/ai_companion/ui/chat_screen.dart';
import 'package:solace/features/authentication/cubit/auth_cubit.dart';
import 'package:solace/features/home/cubit/quote_cubit.dart';
import 'package:solace/features/home/ui/home_screen.dart';
import 'package:solace/features/home/ui/widgets/quick_actions.dart';
import 'package:solace/features/home/ui/widgets/quote_card.dart';
import 'package:solace/features/home/ui/widgets/week_strip.dart';
import 'package:solace/features/journal/cubit/journal_cubit.dart';
import 'package:solace/features/journal/ui/journal_editor_screen.dart';
import 'package:solace/features/mood_tracking/cubit/insight_cubit.dart';
import 'package:solace/features/mood_tracking/cubit/mood_cubit.dart';
import 'package:solace/features/mood_tracking/ui/mood_screen.dart';
import 'package:solace/features/mood_tracking/ui/sections/mood_calendar_screen.dart';
import 'package:solace/features/mood_tracking/ui/sections/mood_history_screen.dart';
import 'package:solace/features/mood_tracking/ui/sections/mood_insights_screen.dart';
import 'package:solace/features/mood_tracking/ui/sections/mood_today_screen.dart';
import 'package:solace/features/settings/cubit/settings_cubit.dart';
import 'package:solace/features/shell/nav_cubit.dart';
import 'package:solace/features/shell/widgets/alex_companion.dart';
import 'package:solace/features/shell/widgets/floating_alex_button.dart';
import 'package:solace/shared/shared.dart';

import 'support/fakes.dart';

/// Nobody signed in is enough: Home only reads the name.
class _SignedOutAuth implements AuthRepository {
  @override
  Future<AppUser?> currentUser() async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeQuotes implements QuoteRepository {
  _FakeQuotes(this.quote);

  final String quote;

  @override
  Future<DailyQuote> getQuote() async => DailyQuote(
    quote: quote,
    author: 'Someone',
    origin: QuoteOrigin.current,
  );
}

/// The test font draws every letter as a full block, which says nothing
/// about what fits. Roboto comes with Flutter and has realistic widths.
Future<void> _loadRoboto() async {
  final dir =
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
  final loader = FontLoader('Roboto');
  for (final weight in ['Regular', 'Medium', 'Bold']) {
    loader.addFont(
      File('$dir/Roboto-$weight.ttf').readAsBytes().then(
        (bytes) => ByteData.view(bytes.buffer),
      ),
    );
  }
  await loader.load();
}

/// The sizes of AppTypography, whose own fonts are fetched at run time.
ThemeData _sizedTheme(SolacePalette palette) {
  TextStyle style(double size, double height, [FontWeight? weight]) =>
      TextStyle(
        fontFamily: 'Roboto',
        fontSize: size,
        height: height,
        fontWeight: weight,
      );
  return testTheme(palette).copyWith(
    textTheme: TextTheme(
      displaySmall: style(40, 1.12, FontWeight.w600),
      headlineLarge: style(34, 1.12, FontWeight.w600),
      headlineMedium: style(29, 1.12, FontWeight.w600),
      headlineSmall: style(24, 1.12, FontWeight.w600),
      titleLarge: style(19, 1.4, FontWeight.w700),
      titleMedium: style(16, 1.4, FontWeight.w700),
      titleSmall: style(14, 1.4, FontWeight.w700),
      bodyLarge: style(16, 1.6),
      bodyMedium: style(14, 1.5),
      bodySmall: style(12.5, 1.4),
      labelLarge: style(15, 1.4, FontWeight.w700),
      labelMedium: style(13, 1.4, FontWeight.w700),
      labelSmall: style(11.5, 1.4, FontWeight.w600),
    ),
  );
}

void main() {
  setUpAll(_loadRoboto);

  late FakeMoodRepository moods;
  late FakeJournalRepository journals;
  late String quote;

  setUp(() {
    quote = 'Breathe.';
    moods = FakeMoodRepository();
    journals = FakeJournalRepository();
  });

  void logSomeDays() {
    final now = DateTime.now();
    for (var i = 0; i < 6; i++) {
      moods.saved.add(
        MoodEntry(
          id: 'm$i',
          mood: Mood.values[i % Mood.values.length],
          date: now.subtract(Duration(days: i)),
          emotions: const ['Hopeful', 'Tired', 'Grateful'],
          note: 'A note',
        ),
      );
    }
    journals.saved.add(entry(id: 'j', title: 'My entry', at: now));
  }

  Future<void> settle(WidgetTester tester) async {
    // Some art floats forever, so pumpAndSettle would never finish.
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> pump(
    WidgetTester tester,
    Widget home, {
    Size size = const Size(390, 844),
    double scale = 1,
    EdgeInsets padding = EdgeInsets.zero,
    SolacePalette palette = SolacePalette.light,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider(create: (_) => MoodCubit(moods)..load()),
          BlocProvider(create: (_) => JournalCubit(journals)..load()),
          BlocProvider(create: (_) => InsightCubit(FakeInsightRepository())),
          BlocProvider(create: (_) => SettingsCubit(FakeSettingsRepository())),
          BlocProvider(create: (_) => NavCubit()),
          BlocProvider(create: (_) => AuthCubit(_SignedOutAuth())),
          BlocProvider(create: (_) => QuoteCubit(_FakeQuotes(quote))..load()),
        ],
        child: MaterialApp(
          theme: _sizedTheme(palette),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(scale),
              padding: padding,
            ),
            child: child!,
          ),
          home: home,
        ),
      ),
    );
    await settle(tester);
  }

  const options = ['Today', 'Calendar', 'Insights', 'History'];

  /// An option on the Mood hub, by its name.
  Finder option(String name) => find.bySemanticsLabel(RegExp('^$name\\. '));

  group('Mood hub', () {
    for (final (name, palette) in [
      ('light', SolacePalette.light),
      ('dark', SolacePalette.dark),
    ]) {
      for (final size in const [
        Size(320, 568),
        Size(360, 640),
        Size(390, 844),
        Size(412, 915),
        Size(800, 1280),
      ]) {
        for (final scale in [1.0, 1.3, 2.0]) {
          testWidgets(
            'fits ${size.width.toInt()}x${size.height.toInt()}, text x$scale '
            '($name): no scrolling, clear of the nav bar',
            (tester) async {
              const padding = EdgeInsets.only(top: 24, bottom: 48);
              await pump(
                tester,
                const MoodScreen(),
                size: size,
                scale: scale,
                padding: padding,
                palette: palette,
              );
              expect(tester.takeException(), isNull);
              expect(find.byType(Scrollable), findsNothing);
              for (final o in options) {
                final box = tester.getRect(option(o));
                expect(box.height, greaterThanOrEqualTo(48), reason: o);
                expect(
                  box.bottom,
                  lessThanOrEqualTo(
                    size.height - padding.bottom - AppSpacing.navBarReserve + 0.01,
                  ),
                  reason: o,
                );
              }
            },
          );
        }
      }
    }

    testWidgets('each option opens its own section, and back returns', (
      tester,
    ) async {
      logSomeDays();
      moods.saved.removeAt(0); // not checked in today yet
      await pump(tester, const MoodScreen());
      // Sections stay off the hub until opened.
      expect(find.text('MOOD MIX'), findsNothing);
      expect(find.text('My entry'), findsNothing);

      for (final (label, type) in [
        ('Today', MoodTodayScreen),
        ('Calendar', MoodCalendarScreen),
        ('Insights', MoodInsightsScreen),
        ('History', MoodHistoryScreen),
      ]) {
        await tester.tap(option(label));
        await settle(tester);
        expect(find.byType(type), findsOneWidget, reason: label);
        expect(tester.takeException(), isNull);
        await tester.tap(find.byTooltip('Back'));
        await settle(tester);
        expect(find.byType(type), findsNothing, reason: label);
        expect(find.byType(MoodScreen), findsOneWidget);
      }
    });

    testWidgets('a check-in made in Today shows on the hub', (tester) async {
      await pump(tester, const MoodScreen());
      await tester.tap(find.text('How are you feeling?'));
      await settle(tester);
      await tester.tap(find.text('Calm'));
      await settle(tester);
      expect(moods.saved.single.mood, Mood.calm);
      await tester.tap(find.byTooltip('Back'));
      await settle(tester);
      expect(find.text('Feeling calm'), findsOneWidget);
      expect(find.text('1 day so far'), findsOneWidget);
      // One check-in is too little to call it "mostly" anything.
      expect(find.text('Just getting started'), findsOneWidget);
    });

    testWidgets('History names the latest days', (tester) async {
      final now = DateTime.now();
      for (final ago in [0, 1, 40]) {
        journals.saved.add(
          entry(id: 'h$ago', at: DateTime(now.year, now.month, now.day - ago)),
        );
      }
      await pump(tester, const MoodScreen());
      final old = AppDates.shortDate(
        DateTime(now.year, now.month, now.day - 40),
      );
      expect(find.text('Today, yesterday, $old'), findsOneWidget);
    });

    testWidgets('Insights names the most common mood, or says it is mixed', (
      tester,
    ) async {
      void log(List<Mood> days) {
        moods.saved.clear();
        for (final (i, m) in days.indexed) {
          moods.saved.add(
            MoodEntry(
              id: 'd$i',
              mood: m,
              date: DateTime.now().subtract(Duration(days: i)),
            ),
          );
        }
      }

      log([Mood.calm, Mood.low, Mood.calm, Mood.joyful]);
      await pump(tester, const MoodScreen());
      expect(
        find.bySemanticsLabel('Insights. Mostly calm, last 30 days'),
        findsOneWidget,
      );

      await pump(tester, const SizedBox());
      log([Mood.calm, Mood.low, Mood.joyful]);
      await pump(tester, const MoodScreen(key: ValueKey('second')));
      await tester
          .element(find.byType(MoodScreen))
          .read<MoodCubit>()
          .load();
      await settle(tester);
      expect(find.text('A mix of moods'), findsOneWidget);
    });

    testWidgets('Insights switches between week and 30 days', (tester) async {
      logSomeDays();
      await pump(tester, const MoodInsightsScreen());
      expect(find.text('This week'), findsOneWidget);
      await tester.tap(find.text('30 days'));
      await settle(tester);
      expect(find.text('Last 30 days'), findsOneWidget);
    });

    testWidgets('a calendar day opens its details', (tester) async {
      logSomeDays();
      await pump(tester, const MoodCalendarScreen());
      await tester.tap(find.text('${DateTime.now().day}').first);
      await settle(tester);
      expect(find.text('DAILY REFLECTION'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a history day opens its details, also with large text', (
      tester,
    ) async {
      logSomeDays();
      await pump(tester, const MoodHistoryScreen(), scale: 1.5);
      await tester.tap(find.textContaining('Today').first);
      await settle(tester);
      expect(find.text('DAILY REFLECTION'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    for (final (name, page) in <(String, Widget)>[
      ('Today', const MoodTodayScreen()),
      ('Calendar', const MoodCalendarScreen()),
      ('Insights', const MoodInsightsScreen()),
      ('History', const MoodHistoryScreen()),
    ]) {
      testWidgets('$name has one scroll view at most, on a small phone', (
        tester,
      ) async {
        logSomeDays();
        await pump(tester, page, size: const Size(360, 640));
        expect(tester.takeException(), isNull);
        expect(
          find.byType(Scrollable).evaluate().length,
          lessThanOrEqualTo(1),
        );
      });
    }
  });

  group('Home', () {
    /// How far the dashboard could scroll: 0 means it fits.
    double scrollRoom(WidgetTester tester) => tester
        .state<ScrollableState>(find.byType(Scrollable))
        .position
        .maxScrollExtent;

    for (final (name, palette) in [
      ('light', SolacePalette.light),
      ('dark', SolacePalette.dark),
    ]) {
      for (final (size, scale, fits) in const [
        (Size(360, 640), 1.0, true),
        (Size(360, 640), 1.3, true),
        (Size(360, 800), 1.0, true),
        (Size(360, 800), 1.3, true),
        (Size(390, 844), 1.0, true),
        (Size(412, 915), 1.0, true),
        (Size(412, 915), 1.3, true),
        (Size(412, 915), 2.0, true),
        (Size(800, 1280), 1.0, true),
        // Very large text on a small phone scrolls rather than clips.
        (Size(360, 640), 2.0, false),
        (Size(320, 568), 2.0, false),
      ]) {
        testWidgets(
          '${fits ? 'fits without scrolling' : 'never clips'} at '
          '${size.width.toInt()}x${size.height.toInt()}, text x$scale ($name)',
          (tester) async {
            logSomeDays();
            await pump(
              tester,
              const HomeScreen(),
              size: size,
              scale: scale,
              padding: const EdgeInsets.only(top: 24, bottom: 24),
              palette: palette,
            );
            expect(tester.takeException(), isNull);
            if (fits) expect(scrollRoom(tester), 0);
            expect(find.text('Your last 7 days'), findsOneWidget);
            expect(find.text("Today's writing"), findsOneWidget);
          },
        );
      }
    }

    testWidgets('the buttons open the editor, the check-in and Alex', (
      tester,
    ) async {
      await pump(tester, const HomeScreen());
      final actions = find.byType(QuickActions);
      Finder button(String name) =>
          find.descendant(of: actions, matching: find.text(name));
      expect(
        find.descendant(of: actions, matching: find.byType(MoodFace)),
        findsNWidgets(5),
      );
      final nav = tester.element(actions).read<NavCubit>();

      await tester.tap(button('Log mood'));
      await settle(tester);
      expect(find.text('How are you feeling today?'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await settle(tester);

      await tester.tap(button('Talk'));
      await settle(tester);
      expect(nav.state, NavCubit.companion);

      await tester.tap(button('New entry'));
      await settle(tester);
      expect(find.byType(JournalEditorScreen), findsOneWidget);
    });

    testWidgets('on a small phone the buttons are words only', (tester) async {
      await pump(tester, const HomeScreen(), size: const Size(360, 640));
      final actions = find.byType(QuickActions);
      expect(
        find.descendant(of: actions, matching: find.byType(MoodFace)),
        findsNothing,
      );
      expect(find.text('New entry'), findsOneWidget);
      expect(tester.getSize(actions).height, greaterThanOrEqualTo(48));
    });

    testWidgets('shows the week, opens a day and the calendar', (tester) async {
      logSomeDays();
      await pump(tester, const HomeScreen());
      expect(find.text('My entry'), findsNothing); // no entry list
      expect(find.byType(WeekStrip), findsOneWidget);

      final today = find.bySemanticsLabel(RegExp('^Today, mood'));
      expect(today, findsOneWidget);
      expect(tester.getSize(today).height, greaterThanOrEqualTo(48));
      await tester.tap(today);
      await settle(tester);
      expect(find.text('DAILY REFLECTION'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await settle(tester);

      await tester.tap(find.text('See all'));
      await settle(tester);
      expect(find.byType(MoodCalendarScreen), findsOneWidget);
    });

    testWidgets('a check-in updates the mood card and the week', (
      tester,
    ) async {
      await pump(tester, const HomeScreen());
      expect(
        find.bySemanticsLabel('Today, no mood recorded, no journal entry'),
        findsOneWidget,
      );
      await tester.tap(find.text('How do you feel?'));
      await settle(tester);
      await tester.tap(find.text('Calm'));
      await settle(tester);
      await tester.ensureVisible(find.textContaining('Save'));
      await tester.tap(find.textContaining('Save'));
      await settle(tester);
      expect(find.text('Feeling calm'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Today, mood Calm, no journal entry'),
        findsOneWidget,
      );
    });

    testWidgets('the quote opens in full, however long it is', (tester) async {
      quote = List.filled(40, 'Go gently through the day.').join(' ');
      await pump(tester, const HomeScreen(), size: const Size(360, 640));
      expect(tester.takeException(), isNull);
      expect(scrollRoom(tester), 0);
      await tester.tap(find.byType(QuoteCard));
      await settle(tester);
      expect(find.text('Write about this'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the resting Alex button covers no text or day', (
      tester,
    ) async {
      // The longest mood word.
      moods.saved.add(
        MoodEntry(id: 's', mood: Mood.stressed, date: DateTime.now()),
      );
      SharedPreferences.setMockInitialValues({});
      for (final (size, scale) in const [
        (Size(360, 640), 1.0),
        (Size(360, 640), 1.3),
        (Size(390, 844), 1.0),
        (Size(412, 915), 1.0),
        (Size(412, 915), 1.3),
      ]) {
        await pump(
          tester,
          Stack(
            children: [
              const HomeScreen(),
              Positioned.fill(
                child: FloatingAlexButton(
                  bottomReserved: 24 + AppSpacing.navBarReserve,
                  onPressed: () {},
                ),
              ),
            ],
          ),
          size: size,
          scale: scale,
          padding: const EdgeInsets.only(top: 24, bottom: 24),
        );
        final button = tester.getRect(find.bySemanticsLabel('Talk to Alex'));
        // The bubble hangs over the top left, on screens wide enough for it.
        final bubble = tester
            .widget<AlexCompanion>(find.byType(AlexCompanion))
            .showBubble;
        expect(bubble, size.width >= 400 * scale);
        final covered = [
          button,
          if (bubble)
            Rect.fromLTRB(
              button.left - AlexCompanion.overhangSide,
              button.top - AlexCompanion.overhangTop,
              button.left + 6,
              button.top + 2,
            ),
        ];
        for (final f in [
          find.text("Today's writing"),
          find.text('A blank page'),
          find.text('Feeling stressed'),
          find.textContaining('At '),
          find.byType(WeekStrip),
        ]) {
          expect(f, findsOneWidget);
          expect(
            covered.any(tester.getRect(f).overlaps),
            isFalse,
            reason: '$f at $size, text x$scale',
          );
        }
      }
    });
  });

  testWidgets('Alex has one identity: no mode switch', (tester) async {
    final chat = ChatCubit(FakeChatRepository(), OfflineAlex());
    addTearDown(chat.close);
    await chat.start();
    await pump(
      tester,
      BlocProvider.value(value: chat, child: const ChatScreen()),
      size: const Size(800, 1000),
    );
    expect(find.text("Hi, I'm Alex"), findsOneWidget);
    expect(find.text('Psychology-inspired AI companion'), findsOneWidget);
    expect(find.textContaining('Friend'), findsNothing);
    expect(find.textContaining('mode'), findsNothing);
  });
}

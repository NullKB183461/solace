import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:solace/data/data.dart';
import 'package:solace/features/journal/cubit/journal_cubit.dart';
import 'package:solace/features/journal/ui/journal_list_screen.dart';
import 'package:solace/features/settings/cubit/settings_cubit.dart';

import 'support/fakes.dart';

void main() {
  late FakeJournalRepository repo;
  late JournalDraftStore store;
  late JournalCubit cubit;
  late SettingsCubit settings;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    repo = FakeJournalRepository()
      ..saved.addAll([
        entry(id: 'a', title: 'Walk', mood: Mood.calm, tags: ['nature']),
        entry(id: 'b', title: 'Deadline', mood: Mood.stressed, tags: ['work']),
      ]);
    store = JournalDraftStore(userId: () => 'u1');
    await store.write(
      JournalDraft(
        key: JournalDraft.newEntryKey,
        title: 'Unfinished thought',
        content: 'Started this on the bus',
        createdAt: DateTime(2026, 12, 4, 8),
        savedAt: DateTime(2026, 12, 4, 8, 10),
      ),
    );
    cubit = JournalCubit(repo, drafts: store);
    settings = SettingsCubit(FakeSettingsRepository());
    await cubit.load();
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
        child: MaterialApp(theme: testTheme(), home: const JournalListScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows unfinished drafts above entries', (tester) async {
    await pumpList(tester);
    expect(find.text('UNFINISHED DRAFTS'), findsOneWidget);
    expect(find.text('Unfinished thought'), findsOneWidget);
    expect(find.text('Walk'), findsOneWidget);
  });

  testWidgets('active filters are visible and clear one by one', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpList(tester);
    cubit
      ..setMoodFilter(Mood.calm)
      ..setTagFilter('nature');
    await tester.pumpAndSettle();

    expect(find.text('Walk'), findsOneWidget);
    expect(find.text('Deadline'), findsNothing);
    expect(find.text('1 entry found'), findsOneWidget);
    // Drafts are hidden while filtering.
    expect(find.text('Unfinished thought'), findsNothing);

    await tester.tap(find.bySemanticsLabel('Tag nature. Remove filter'));
    await tester.pumpAndSettle();
    expect(cubit.state.tagFilter, isNull);
    expect(cubit.state.moodFilter, Mood.calm);

    await tester.tap(find.text('Clear all'));
    await tester.pumpAndSettle();
    expect(cubit.state.hasAdjustments, isFalse);
    expect(find.text('Deadline'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('search box follows a reset made elsewhere', (tester) async {
    await pumpList(tester);
    await tester.enterText(find.byType(TextField), 'deadline');
    await tester.pumpAndSettle();
    expect(find.text('Walk'), findsNothing);

    cubit.clearFilters();
    await tester.pumpAndSettle();
    expect(find.text('deadline'), findsNothing);
    expect(find.text('Walk'), findsOneWidget);
  });
}

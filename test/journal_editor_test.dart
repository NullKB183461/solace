import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:solace/data/data.dart';
import 'package:solace/features/journal/cubit/journal_cubit.dart';
import 'package:solace/features/journal/ui/journal_editor_screen.dart';

import 'support/fakes.dart';

void main() {
  late FakeJournalRepository repo;
  late JournalDraftStore store;
  late JournalCubit cubit;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    repo = FakeJournalRepository();
    store = JournalDraftStore(userId: () => 'u1');
    cubit = JournalCubit(repo, drafts: store);
  });
  tearDown(() => cubit.close());

  Future<void> pumpHost(WidgetTester tester, {JournalEntry? editing}) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      BlocProvider.value(
        value: cubit,
        child: MaterialApp(
          theme: testTheme(),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => JournalEditorScreen(entry: editing),
                    ),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> open(WidgetTester tester) async {
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Finder field(int i) => find.byType(TextField).at(i);

  /// Android back button / gesture.
  Future<void> systemBack(WidgetTester tester) async {
    final dynamic app = tester.state(find.byType(WidgetsApp));
    await app.didPopRoute();
    await tester.pumpAndSettle();
  }

  testWidgets('writing is kept as a draft while typing', (tester) async {
    await pumpHost(tester);
    await open(tester);
    expect(find.text('Private to you'), findsOneWidget);

    await tester.enterText(field(0), 'Rainy morning');
    await tester.enterText(field(1), 'The sound of rain was calming.');
    await tester.pump();
    expect(find.text('Unsaved changes'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump();
    expect(find.text('Draft kept on this device'), findsOneWidget);
    final kept = await store.read(JournalDraft.newEntryKey);
    expect(kept?.content, 'The sound of rain was calming.');

    // Leave cleanly so no timers are pending.
    await systemBack(tester);
    await tester.tap(find.text('Keep draft'));
    await tester.pumpAndSettle();
  });

  testWidgets('system back asks before leaving, and the draft comes back', (
    tester,
  ) async {
    await pumpHost(tester);
    await open(tester);
    await tester.enterText(field(0), 'Half a thought');
    await tester.enterText(field(1), 'I started writing and then');
    await tester.pump();

    await systemBack(tester);
    expect(find.text('Leave this entry?'), findsOneWidget);

    // "Keep writing" stays in the editor with the text intact.
    await tester.tap(find.text('Keep writing'));
    await tester.pumpAndSettle();
    expect(find.text('I started writing and then'), findsOneWidget);

    await systemBack(tester);
    await tester.tap(find.text('Keep draft'));
    await tester.pumpAndSettle();
    expect(find.text('open'), findsOneWidget);

    await open(tester);
    expect(find.text('I started writing and then'), findsOneWidget);
    expect(find.textContaining('Picked up your draft'), findsOneWidget);

    // Discarding needs an explicit choice, then leaves nothing behind.
    await tester.enterText(field(1), 'I started writing and then stopped');
    await tester.pump();
    await systemBack(tester);
    await tester.tap(find.text('Discard draft'));
    await tester.pumpAndSettle();
    expect(await store.read(JournalDraft.newEntryKey), isNull);
  });

  testWidgets('leaving an untouched editor does not ask', (tester) async {
    await pumpHost(tester);
    await open(tester);
    await systemBack(tester);
    expect(find.text('Leave this entry?'), findsNothing);
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('a failed save keeps the draft and offers retry', (tester) async {
    await pumpHost(tester);
    await open(tester);
    await tester.enterText(field(0), 'Offline day');
    await tester.enterText(field(1), 'Writing on the train');
    await tester.pump();

    repo.failSaves = true;
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(
      find.text('Not saved yet · draft kept on this device'),
      findsOneWidget,
    );
    expect(find.text('Retry'), findsOneWidget);
    expect((await store.read('new'))?.content, 'Writing on the train');

    // Retry succeeds; the draft is gone and the editor closes.
    repo.failSaves = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(repo.saved.single.title, 'Offline day');
    expect(await store.read('new'), isNull);
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('a save queued offline says it will sync', (tester) async {
    repo.synced = false;
    await pumpHost(tester);
    await open(tester);
    await tester.enterText(field(0), 'Plane');
    await tester.enterText(field(1), 'No signal up here');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.textContaining("sync when you're back online"), findsOneWidget);
  });

  testWidgets('editing an entry restores unsaved edits for that entry', (
    tester,
  ) async {
    final original = entry(id: 'e1', title: 'Saved title', content: 'Saved');
    await cubit.save(original);
    await store.write(
      JournalDraft(
        key: 'e1',
        title: 'Saved title',
        content: 'Saved, plus more I never saved',
        createdAt: original.createdAt,
        savedAt: DateTime(2026, 12, 4, 10),
      ),
    );
    await pumpHost(tester, editing: original);
    await open(tester);
    expect(find.text('Saved, plus more I never saved'), findsOneWidget);
    expect(find.textContaining('unsaved changes from'), findsOneWidget);

    // Going back to the saved version asks first.
    await tester.tap(find.text('Go back to saved version'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove changes'));
    await tester.pumpAndSettle();
    expect(find.text('Saved'), findsOneWidget);
    expect(await store.read('e1'), isNull);
  });
}

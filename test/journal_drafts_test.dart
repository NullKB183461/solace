import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:solace/data/data.dart';
import 'package:solace/features/journal/cubit/journal_cubit.dart';

import 'support/fakes.dart';

JournalDraft draft(String key, {String content = 'unsaved words'}) =>
    JournalDraft(
      key: key,
      title: 'A day',
      content: content,
      createdAt: DateTime(2026, 12, 4, 9),
      savedAt: DateTime(2026, 12, 4, 9, 5),
      mood: Mood.okay,
      category: 'Reflection',
      tags: const ['rest'],
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('JournalDraftStore', () {
    test('round-trips a draft', () async {
      final store = JournalDraftStore(userId: () => 'u1');
      expect(await store.write(draft('new')), isTrue);
      final read = await store.read('new');
      expect(read, isNotNull);
      expect(read!.content, 'unsaved words');
      expect(read.mood, Mood.okay);
      expect(read.tags, ['rest']);
      expect(read.isNewEntry, isTrue);
    });

    test('keeps each user separate', () async {
      var uid = 'u1';
      final store = JournalDraftStore(userId: () => uid);
      await store.write(draft('new', content: 'mine'));
      uid = 'u2';
      expect(await store.read('new'), isNull);
      expect(await store.all(), isEmpty);
      uid = 'u1';
      expect((await store.read('new'))!.content, 'mine');
    });

    test('does nothing when signed out', () async {
      final store = JournalDraftStore(userId: () => null);
      expect(await store.write(draft('new')), isFalse);
      expect(await store.all(), isEmpty);
    });

    test('clear removes only that user', () async {
      var uid = 'u1';
      final store = JournalDraftStore(userId: () => uid);
      await store.write(draft('new'));
      uid = 'u2';
      await store.write(draft('new'));
      await store.clear(userId: 'u1');
      expect(await store.all(), hasLength(1));
      uid = 'u1';
      expect(await store.all(), isEmpty);
    });

    test('ignores unreadable data', () async {
      SharedPreferences.setMockInitialValues({
        'journal_draft.u1.new': 'not json',
      });
      final store = JournalDraftStore(userId: () => 'u1');
      expect(await store.read('new'), isNull);
      expect(await store.all(), isEmpty);
    });
  });

  group('JournalCubit drafts', () {
    late FakeJournalRepository repo;
    late JournalDraftStore store;
    late JournalCubit cubit;

    setUp(() {
      repo = FakeJournalRepository();
      store = JournalDraftStore(userId: () => 'u1');
      cubit = JournalCubit(repo, drafts: store);
    });
    tearDown(() => cubit.close());

    test('a successful save removes the draft', () async {
      await cubit.keepDraft(draft('new'));
      expect(cubit.state.drafts, hasLength(1));
      final synced = await cubit.save(entry(id: 'x'), draftKey: 'new');
      expect(synced, isTrue);
      expect(await store.read('new'), isNull);
      expect(cubit.state.drafts, isEmpty);
      expect(cubit.state.entries.single.id, 'x');
    });

    test('a failed save keeps the draft', () async {
      await cubit.keepDraft(draft('new'));
      repo.failSaves = true;
      await expectLater(
        cubit.save(entry(id: 'x'), draftKey: 'new'),
        throwsStateError,
      );
      expect(await store.read('new'), isNotNull);
      expect(cubit.state.drafts, hasLength(1));
    });

    test('reports a save queued offline', () async {
      repo.synced = false;
      expect(await cubit.save(entry(id: 'x')), isFalse);
    });

    test('load picks up drafts from the device', () async {
      await store.write(draft('new'));
      await cubit.load();
      expect(cubit.state.drafts.single.key, 'new');
    });

    test('deleting an entry drops its unsaved edits', () async {
      await cubit.save(entry(id: 'x'));
      await cubit.keepDraft(draft('x'));
      await cubit.delete('x');
      expect(await store.read('x'), isNull);
    });
  });
}

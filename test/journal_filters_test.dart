import 'package:flutter_test/flutter_test.dart';
import 'package:solace/core/utils/load_status.dart';
import 'package:solace/data/data.dart';
import 'package:solace/features/journal/cubit/journal_cubit.dart';

import 'support/fakes.dart';

void main() {
  final entries = [
    entry(
      id: 'a',
      title: 'Morning walk',
      content: 'Fresh air by the river',
      mood: Mood.calm,
      category: 'Health',
      tags: ['nature', 'rest'],
      at: DateTime(2026, 12, 3, 8),
    ),
    entry(
      id: 'b',
      title: 'Deadline',
      content: 'Too many meetings',
      mood: Mood.stressed,
      category: 'Work',
      tags: ['work'],
      at: DateTime(2026, 11, 20, 18),
    ),
    entry(
      id: 'c',
      title: 'Thank you notes',
      content: 'Grateful for friends',
      category: 'Gratitude',
      tags: ['friends', 'grateful'],
      at: DateTime(2026, 10, 2, 21),
    ),
  ];
  JournalState state() =>
      JournalState(status: LoadStatus.ready, entries: entries);
  List<String> ids(JournalState s) => s.visible.map((e) => e.id).toList();

  group('search', () {
    test('matches title, content, category, tags and mood', () {
      expect(ids(state().copyWith(query: 'river')), ['a']);
      expect(ids(state().copyWith(query: 'work')), ['b']);
      expect(ids(state().copyWith(query: 'calm')), ['a']);
      expect(ids(state().copyWith(query: 'STRESSED')), ['b']);
    });

    test('every word must match', () {
      expect(ids(state().copyWith(query: 'calm river')), ['a']);
      expect(ids(state().copyWith(query: 'calm meetings')), isEmpty);
    });

    test('a leading # searches tags only', () {
      expect(ids(state().copyWith(query: '#gra')), ['c']);
      // "work" is also a category word, but #work only matches the tag.
      expect(ids(state().copyWith(query: '#work')), ['b']);
      expect(ids(state().copyWith(query: '#river')), isEmpty);
    });
  });

  group('filters', () {
    test('mood, category, tag and dates combine', () {
      expect(ids(state().copyWith(moodFilter: Mood.calm)), ['a']);
      expect(ids(state().copyWith(categoryFilter: 'Work')), ['b']);
      expect(ids(state().copyWith(tagFilter: 'friends')), ['c']);
      final nov = JournalDateRange.days(
        DateTime(2026, 11, 1),
        DateTime(2026, 11, 30),
      );
      expect(ids(state().copyWith(dateRange: nov)), ['b']);
      expect(
        ids(state().copyWith(dateRange: nov, moodFilter: Mood.calm)),
        isEmpty,
      );
    });

    test('date range includes both end days', () {
      final range = JournalDateRange.days(
        DateTime(2026, 12, 3),
        DateTime(2026, 12, 3),
      );
      expect(range.contains(DateTime(2026, 12, 3, 23, 59)), isTrue);
      expect(range.contains(DateTime(2026, 12, 4)), isFalse);
      expect(range.label, 'Dec 3');
    });

    test('last N days is a preset ending today', () {
      final r = JournalDateRange.lastDays(7, now: DateTime(2026, 12, 4, 15));
      expect(r.presetDays, 7);
      expect(r.start, DateTime(2026, 11, 28));
      expect(r.contains(DateTime(2026, 12, 4, 23)), isTrue);
    });

    test('sort order is not a filter but is an adjustment', () {
      final s = state().copyWith(newestFirst: false);
      expect(s.hasFilters, isFalse);
      expect(s.hasAdjustments, isTrue);
      expect(ids(s), ['c', 'b', 'a']);
    });

    test('used tags are ordered by how often they appear', () {
      final s = JournalState(
        entries: [
          entry(id: '1', tags: ['rest', 'work']),
          entry(id: '2', tags: ['work']),
        ],
      );
      expect(s.usedTags, ['work', 'rest']);
    });
  });

  group('cubit', () {
    test('filters clear one at a time or all together', () {
      final cubit = JournalCubit(FakeJournalRepository())
        ..setQuery('walk')
        ..setMoodFilter(Mood.calm)
        ..setTagFilter('nature')
        ..setDateRange(JournalDateRange.lastDays(30))
        ..setCategoryFilter('Health')
        ..setNewestFirst(false);

      cubit.setTagFilter(null);
      expect(cubit.state.tagFilter, isNull);
      expect(cubit.state.moodFilter, Mood.calm);

      cubit.clearFilters();
      final s = cubit.state;
      expect(s.query, '');
      expect(s.moodFilter, isNull);
      expect(s.categoryFilter, isNull);
      expect(s.dateRange, isNull);
      expect(s.newestFirst, isTrue);
      expect(s.hasAdjustments, isFalse);
      cubit.close();
    });
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/core.dart';
import '../../../../data/data.dart';
import '../../../../shared/shared.dart';
import '../../../journal/cubit/journal_cubit.dart';
import '../../../settings/cubit/settings_cubit.dart';
import '../../../journal/ui/journal_detail_screen.dart';
import '../../../journal/ui/journal_editor_screen.dart';
import '../../cubit/insight_cubit.dart';
import '../../cubit/mood_cubit.dart';
import 'check_in_sheet.dart';
import 'day_index.dart';

/// Everything recorded for one day: mood, the nightly daily reflection
/// (analysis), and journal entries. Shown in a bottom sheet (with full
/// journal text) from the calendar and from History.
class DayDetails extends StatelessWidget {
  const DayDetails({
    super.key,
    required this.day,
    this.fullJournal = false,
  });

  final DateTime day;

  /// Show complete journal text instead of a short preview.
  final bool fullJournal;

  /// Opens the full details for [day] in a bottom sheet.
  static Future<void> showSheet(BuildContext context, DateTime day) {
    final insights = context.read<InsightCubit>();
    final date = AppDates.dateOnly(day);
    final isPast = date.isBefore(AppDates.dateOnly(DateTime.now()));
    final ready = insights.state.forDay(date)?.isReady ?? false;
    // A past day's reflection may have been prepared since the month was
    // first loaded: re-read it, and ask the backend to catch up if it's late.
    insights.loadMonth(day, force: isPast && !ready);
    if (isPast && !ready) {
      final index = DayIndex(
        moods: context.read<MoodCubit>().state.entries,
        journals: context.read<JournalCubit>().state.entries,
      );
      if (index.hasActivity(date)) insights.syncWithServer();
    }
    return showSoftSheet<void>(
      context,
      builder: (sheetContext) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(sheetContext).size.height * 0.85,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
          child: DayDetails(day: day, fullJournal: true),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final moods = context.watch<MoodCubit>().state;
    final journals = context.watch<JournalCubit>().state;
    final insights = context.watch<InsightCubit>().state;
    final index = DayIndex(moods: moods.entries, journals: journals.entries);

    final today = AppDates.dateOnly(DateTime.now());
    final date = AppDates.dateOnly(day);
    final isToday = date == today;
    final isFuture = date.isAfter(today);

    final text = context.text;
    final p = context.palette;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppDates.weekdayShort(date).toUpperCase(),
                    style: text.labelSmall?.copyWith(
                      color: p.plum,
                      letterSpacing: 1.3,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    isToday
                        ? 'Today, ${AppDates.shortDate(date)}'
                        : AppDates.longDate(date),
                    style: text.headlineSmall,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (isFuture)
          _Note(
            icon: Icons.nights_stay_outlined,
            text: "This day hasn't happened yet.",
          )
        else ...[
          _Section(
            label: 'Mood',
            child: _MoodPart(
              entry: index.moodOn(date),
              journalMood: index.displayMood(date),
              isToday: isToday,
            ),
          ),
          _Section(
            label: 'Daily reflection',
            child: _AnalysisPart(
              day: date,
              isToday: isToday,
              hasActivity: index.hasActivity(date),
              insight: insights.forDay(date),
              loading: insights.isLoading(date),
              failed: insights.hasFailed(date),
            ),
          ),
          _Section(
            label: 'Journal',
            last: true,
            child: _JournalPart(
              entries: index.journalsOn(date),
              isToday: isToday,
              full: fullJournal,
            ),
          ),
        ],
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.label, required this.child, this.last = false});

  final String label;
  final Widget child;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: context.text.labelSmall?.copyWith(letterSpacing: 1.2),
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: p.textSecondary),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: context.text.bodyMedium?.copyWith(color: p.textSecondary),
          ),
        ),
      ],
    );
  }
}

class _MoodPart extends StatefulWidget {
  const _MoodPart({
    required this.entry,
    required this.journalMood,
    required this.isToday,
  });

  final MoodEntry? entry;

  /// Mood tagged on the day's journal, used when there is no check-in.
  final Mood? journalMood;
  final bool isToday;

  @override
  State<_MoodPart> createState() => _MoodPartState();
}

/// Removing a check-in asks first, then offers Undo; a failure keeps it and
/// offers to try again. Both are shown here rather than as a snackbar,
/// which would sit under this sheet, out of reach.
class _MoodPartState extends State<_MoodPart> {
  /// The check-in just removed, kept so it can be brought back.
  MoodEntry? _removed;
  String? _error;
  bool _busy = false;

  @override
  void didUpdateWidget(_MoodPart old) {
    super.didUpdateWidget(old);
    // A check-in is back (restored, or a new one): Undo no longer applies.
    if (widget.entry != null) _removed = null;
  }

  Future<void> _remove(MoodEntry e) async {
    final ok = await confirmDialog(
      context,
      title: 'Remove this check-in?',
      message: 'You can undo right after.',
      confirmLabel: 'Remove',
      destructive: true,
    );
    if (ok && mounted) await _delete(e);
  }

  Future<void> _delete(MoodEntry e) => _run(
    () => context.read<MoodCubit>().delete(e.id),
    removed: e,
    error:
        "Couldn't remove this check-in. Check your connection and try again.",
  );

  Future<void> _undo(MoodEntry e) => _run(
    () => context.read<MoodCubit>().restore(e),
    removed: null,
    error: "Couldn't bring it back. Check your connection and try again.",
  );

  Future<void> _run(
    Future<void> Function() action, {
    required MoodEntry? removed,
    required String error,
  }) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _removed = removed;
      });
    } catch (_) {
      if (!mounted) return;
      Haptics.medium();
      setState(() {
        _busy = false;
        _error = error;
      });
    }
  }

  /// "Removed" with Undo, or the reason something failed, with Try again.
  Widget? _status(MoodEntry? e) {
    final removed = _removed;
    final VoidCallback? retry;
    final String message;
    if (_error != null) {
      message = _error!;
      retry = removed != null
          ? () => _undo(removed)
          : e != null
          ? () => _delete(e)
          : null;
    } else if (removed != null && e == null) {
      message = 'Check-in removed.';
      retry = null;
    } else {
      return null;
    }
    final p = context.palette;
    final failed = _error != null;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
      decoration: BoxDecoration(
        color: failed
            ? p.danger.withValues(alpha: 0.12)
            : p.accent.withValues(alpha: p.isDark ? 0.18 : 0.28),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              message,
              style: context.text.bodyMedium?.copyWith(
                color: failed ? p.danger : null,
              ),
            ),
          ),
          if (failed && retry != null)
            AppButton(
              label: 'Try again',
              variant: AppButtonVariant.ghost,
              compact: true,
              expand: false,
              onPressed: _busy ? null : retry,
            )
          else if (!failed && removed != null)
            AppButton(
              label: 'Undo',
              variant: AppButtonVariant.ghost,
              compact: true,
              expand: false,
              loading: _busy,
              onPressed: () => _undo(removed),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final status = _status(widget.entry);
    final part = _content(context);
    if (status == null) return part;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [status, part],
    );
  }

  Widget _content(BuildContext context) {
    final entry = widget.entry;
    final journalMood = widget.journalMood;
    final isToday = widget.isToday;
    final text = context.text;
    final p = context.palette;
    final e = entry;
    final mood = e?.mood ?? journalMood;

    if (mood == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Note(
            icon: Icons.sentiment_neutral_rounded,
            text: isToday
                ? 'No check-in yet today.'
                : 'No mood was recorded this day.',
          ),
          if (isToday) ...[
            const SizedBox(height: 12),
            AppButton(
              label: 'Check in',
              icon: Icons.mood_rounded,
              compact: true,
              expand: false,
              onPressed: () => showCheckInSheet(context),
            ),
          ],
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            MoodFace(mood: mood, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(mood.label, style: text.titleMedium),
                  Text(
                    e == null
                        ? 'From your journal entry'
                        : '${mood.blurb} · ${AppDates.time(e.date)}',
                    style: text.bodySmall,
                  ),
                ],
              ),
            ),
            if (isToday && e != null) ...[
              IconButton(
                tooltip: 'Update check-in',
                onPressed: () => showCheckInSheet(context),
                icon: Icon(Icons.edit_rounded, size: 20, color: p.accentText),
              ),
              IconButton(
                tooltip: 'Remove check-in',
                onPressed: _busy ? null : () => _remove(e),
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 20,
                  color: p.textSecondary,
                ),
              ),
            ] else if (!isToday && e != null)
              IconButton(
                tooltip: 'Remove check-in',
                onPressed: _busy ? null : () => _remove(e),
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 20,
                  color: p.textSecondary,
                ),
              ),
          ],
        ),
        if (e != null && e.emotions.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final f in e.emotions) TagChip(label: f, small: true),
            ],
          ),
        ],
        if (e != null && e.note.isNotEmpty) ...[
          const SizedBox(height: 8),
          _Private(
            showLabel: 'Show note',
            child: Text(
              e.note,
              style: text.bodySmall?.copyWith(fontStyle: FontStyle.italic),
            ),
          ),
        ],
        if (isToday && e == null) ...[
          const SizedBox(height: 10),
          AppButton(
            label: 'Check in',
            icon: Icons.mood_rounded,
            compact: true,
            expand: false,
            onPressed: () => showCheckInSheet(context),
          ),
        ],
      ],
    );
  }
}

class _AnalysisPart extends StatelessWidget {
  const _AnalysisPart({
    required this.day,
    required this.isToday,
    required this.hasActivity,
    required this.insight,
    required this.loading,
    required this.failed,
  });

  final DateTime day;
  final bool isToday;

  /// Whether a journal entry or check-in exists for [day].
  final bool hasActivity;
  final DailyInsight? insight;
  final bool loading;
  final bool failed;

  @override
  Widget build(BuildContext context) {
    final i = insight;
    if (i != null && i.isReady) {
      final p = context.palette;
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: p.accent.withValues(alpha: p.isDark ? 0.14 : 0.22),
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Private(
              showLabel: 'Show reflection',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (n, paragraph) in i.paragraphs.indexed) ...[
                    if (n > 0) const SizedBox(height: 8),
                    Text(
                      paragraph,
                      style: context.text.bodyMedium?.copyWith(height: 1.45),
                    ),
                  ],
                  if (i.themes.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final t in i.themes.take(3))
                          TagChip(label: t, small: true),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.auto_awesome_outlined,
                  size: 14,
                  color: p.textSecondary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Written by AI from your entries, so it may miss things '
                    'or get them wrong. It is not a diagnosis.',
                    style: context.text.labelSmall,
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }
    if (loading) {
      return const Shimmer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SkeletonBox(height: 14, radius: 7),
            SizedBox(height: 8),
            SkeletonBox(height: 14, radius: 7),
            SizedBox(height: 8),
            SkeletonBox(height: 14, width: 160, radius: 7),
          ],
        ),
      );
    }
    if (failed) {
      return Row(
        children: [
          const Expanded(
            child: _Note(
              icon: Icons.cloud_off_rounded,
              text: "Couldn't load this day's reflection.",
            ),
          ),
          AppButton(
            label: 'Retry',
            variant: AppButtonVariant.ghost,
            compact: true,
            expand: false,
            onPressed: () =>
                context.read<InsightCubit>().loadMonth(day, force: true),
          ),
        ],
      );
    }
    if (isToday) {
      return const _Note(
        icon: Icons.nightlight_round,
        text: "Today's reflection is prepared overnight, from your journal, mood and chats.",
      );
    }
    final status = i?.status;
    if (status == 'pending' || status == 'processing') {
      return const _Note(
        icon: Icons.hourglass_empty_rounded,
        text: "This day's reflection is being prepared. It'll appear here in a moment.",
      );
    }
    if (status == 'failed') {
      return i!.willRetry
          ? const _Note(
              icon: Icons.hourglass_empty_rounded,
              text: "We couldn't prepare this reflection yet. It will be retried automatically.",
            )
          : const _Note(
              icon: Icons.cloud_off_rounded,
              text: "We couldn't prepare a reflection for this day.",
            );
    }
    // No analysis yet for a past day that has entries: it hasn't been
    // prepared (e.g. a scheduled run was missed). Opening this sheet asked
    // the backend to catch up, so say so instead of "no reflection".
    if (i == null && hasActivity) {
      return const _Note(
        icon: Icons.hourglass_empty_rounded,
        text: "This day's reflection is on its way. Check back in a minute.",
      );
    }
    return const _Note(
      icon: Icons.auto_awesome_outlined,
      text: 'No reflection for this day.',
    );
  }
}

class _JournalPart extends StatelessWidget {
  const _JournalPart({
    required this.entries,
    required this.isToday,
    required this.full,
  });

  final List<JournalEntry> entries;
  final bool isToday;
  final bool full;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = context.text;
    final hide = context.select((SettingsCubit c) => c.state.hidePreviews);
    if (entries.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Note(
            icon: Icons.edit_off_rounded,
            text: isToday
                ? 'No journal entry yet today.'
                : 'No journal entry was written this day.',
          ),
          if (isToday) ...[
            const SizedBox(height: 12),
            AppButton(
              label: 'Write about today',
              icon: Icons.edit_rounded,
              compact: true,
              expand: false,
              variant: AppButtonVariant.soft,
              onPressed: () =>
                  AppRouter.push(context, const JournalEditorScreen()),
            ),
          ],
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.check_circle_rounded, size: 18, color: p.success),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                entries.length == 1
                    ? 'Journal entry available'
                    : '${entries.length} journal entries available',
                style: text.titleSmall,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        for (final e in entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: p.accent.withValues(alpha: p.isDark ? 0.18 : 0.28),
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.md),
                onTap: () =>
                    AppRouter.push(context, JournalDetailScreen(entryId: e.id)),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(e.displayTitle, style: text.titleSmall),
                            const SizedBox(height: 4),
                            if (hide)
                              Text(
                                'Open to read',
                                style: text.bodySmall?.copyWith(
                                  color: p.textSecondary,
                                ),
                              )
                            else
                              Text(
                                e.content.trim().isEmpty
                                    ? 'No text'
                                    : e.content.trim(),
                                style: text.bodySmall?.copyWith(height: 1.45),
                                maxLines: full ? null : 3,
                                overflow: full ? null : TextOverflow.ellipsis,
                              ),
                            const SizedBox(height: 6),
                            Text(
                              '${AppDates.time(e.createdAt)} · ${e.category}',
                              style: text.labelSmall,
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: p.textSecondary),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Private text (a note, a reflection) that stays hidden behind a "Show"
/// button while "Hide entry previews" is on, until the person taps it.
class _Private extends StatefulWidget {
  const _Private({required this.showLabel, required this.child});

  final String showLabel;
  final Widget child;

  @override
  State<_Private> createState() => _PrivateState();
}

class _PrivateState extends State<_Private> {
  bool _revealed = false;

  @override
  Widget build(BuildContext context) {
    final hide = context.select((SettingsCubit c) => c.state.hidePreviews);
    if (!hide || _revealed) return widget.child;
    final p = context.palette;
    return Semantics(
      button: true,
      label: widget.showLabel,
      hint: 'Hidden because Hide entry previews is on',
      excludeSemantics: true,
      onTap: () => setState(() => _revealed = true),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        onTap: () => setState(() => _revealed = true),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.visibility_outlined, size: 18, color: p.accentText),
              const SizedBox(width: 8),
              Text(
                widget.showLabel,
                style: context.text.labelLarge?.copyWith(color: p.accentText),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

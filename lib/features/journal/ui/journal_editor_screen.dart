import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../../../shared/shared.dart';
import '../cubit/journal_cubit.dart';
import 'journal_actions.dart';
import 'widgets/entry_details_sheet.dart';

/// Where the editor's writing stands, shown under the screen title.
enum _SaveStatus {
  /// Nothing changed since opening (or since the last save).
  clean,

  /// Changed; the draft will be kept on the device in a moment.
  unsaved,

  /// Changes kept on this device as a draft, not saved to the journal yet.
  keptOnDevice,
  saving,

  /// The last save attempt failed; the draft is still on the device.
  failed,
}

enum _LeaveChoice { keepDraft, discard }

/// Create or edit an entry. Pass [entry] to edit, [prompt] to start from a prompt.
///
/// Writing is kept on the device as a draft while you type (and when the
/// app goes to the background), so leaving the screen, closing the app or
/// a failed save never loses it. Opening the editor again picks it up.
class JournalEditorScreen extends StatefulWidget {
  const JournalEditorScreen({super.key, this.entry, this.prompt});

  final JournalEntry? entry;
  final String? prompt;

  @override
  State<JournalEditorScreen> createState() => _JournalEditorScreenState();
}

class _JournalEditorScreenState extends State<JournalEditorScreen>
    with WidgetsBindingObserver {
  static const _draftDelay = Duration(milliseconds: 700);

  late final JournalCubit _cubit;
  late final TextEditingController _title = TextEditingController(
    text: widget.entry?.title ?? '',
  );
  late final TextEditingController _content = TextEditingController(
    text: widget.entry?.content ?? '',
  );
  final _titleFocus = FocusNode();

  /// Stable id, so retrying a failed save updates the same entry.
  late final String _id = widget.entry?.id ?? newId();
  late final String _draftKey = widget.entry?.id ?? JournalDraft.newEntryKey;

  /// Set when saving without a title; cleared as soon as one is typed.
  bool _titleMissing = false;

  late Mood? _mood = widget.entry?.mood;
  late String _category =
      widget.entry?.category ?? AppContent.journalCategories.first;
  late List<String> _tags = List<String>.of(
    widget.entry?.tags ?? const <String>[],
  );
  late DateTime _createdAt = widget.entry?.createdAt ?? DateTime.now();
  late String? _prompt = widget.prompt;

  /// Changes not yet saved to the journal (they may be kept as a draft).
  bool _dirty = false;
  _SaveStatus _status = _SaveStatus.clean;

  /// When a draft from an earlier visit was picked up.
  DateTime? _restoredFrom;

  /// Ignore controller events while filling fields programmatically.
  bool _applying = false;
  bool _leaving = false;
  Timer? _draftTimer;

  bool get _isEditing => widget.entry != null;
  bool get _saving => _status == _SaveStatus.saving;

  @override
  void initState() {
    super.initState();
    _cubit = context.read<JournalCubit>();
    WidgetsBinding.instance.addObserver(this);
    _title.addListener(_onTextChanged);
    _content.addListener(_onTextChanged);
    _restoreDraft();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _draftTimer?.cancel();
    // Leaving with changes (e.g. the route was removed some other way):
    // keep them. Fire-and-forget; the store never throws.
    if (_dirty) _keepDraftNow();
    _title.dispose();
    _content.dispose();
    _titleFocus.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Going to the background may be the last chance before the app is
    // closed: keep the writing now instead of waiting for the timer.
    if (state != AppLifecycleState.resumed && _dirty) {
      _draftTimer?.cancel();
      _keepDraftNow();
    }
  }

  // ---------------------------------------------------------------- drafts
  Future<void> _restoreDraft() async {
    final draft = await _cubit.draft(_draftKey);
    // Typing already started (or the screen closed): never overwrite it.
    if (draft == null || !mounted || _dirty) return;
    _applying = true;
    setState(() {
      _title.text = draft.title;
      _content.text = draft.content;
      _mood = draft.mood;
      _category = draft.category ?? _category;
      _tags = List<String>.of(draft.tags);
      _createdAt = draft.createdAt;
      _prompt = widget.prompt ?? draft.prompt;
      _dirty = true;
      _status = _SaveStatus.keptOnDevice;
      _restoredFrom = draft.savedAt;
    });
    _applying = false;
  }

  JournalDraft _currentDraft() => JournalDraft(
    key: _draftKey,
    title: _title.text,
    content: _content.text,
    createdAt: _createdAt,
    savedAt: DateTime.now(),
    mood: _mood,
    category: _category,
    tags: List<String>.of(_tags),
    prompt: _prompt,
  );

  /// Keeps the current writing on the device. A new entry with no words
  /// has nothing worth keeping, so its draft is removed instead.
  Future<bool> _keepDraftNow() async {
    final draft = _currentDraft();
    if (!_isEditing && !draft.hasWriting) {
      await _cubit.discardDraft(_draftKey);
      return true;
    }
    return _cubit.keepDraft(draft);
  }

  void _changed() {
    if (_applying) return;
    _dirty = true;
    if (_status != _SaveStatus.saving) _status = _SaveStatus.unsaved;
    _draftTimer?.cancel();
    _draftTimer = Timer(_draftDelay, () async {
      final ok = await _keepDraftNow();
      if (!mounted || !_dirty || _status == _SaveStatus.saving) return;
      setState(() {
        _status = ok ? _SaveStatus.keptOnDevice : _SaveStatus.unsaved;
      });
    });
  }

  void _onTextChanged() {
    if (_applying) return;
    setState(() {
      _changed();
      if (_titleMissing && _title.text.trim().isNotEmpty) {
        _titleMissing = false;
      }
    });
  }

  /// Throws away the draft and goes back to the saved entry (or a blank
  /// page for a new entry).
  Future<void> _startOver() async {
    final ok = await confirmDialog(
      context,
      title: _isEditing ? 'Go back to the saved entry?' : 'Start over?',
      message: _isEditing
          ? 'Your unsaved changes will be removed.'
          : 'This draft will be removed from this device.',
      confirmLabel: _isEditing ? 'Remove changes' : 'Remove draft',
      destructive: true,
    );
    if (!ok || !mounted) return;
    _draftTimer?.cancel();
    await _cubit.discardDraft(_draftKey);
    if (!mounted) return;
    final e = widget.entry;
    _applying = true;
    setState(() {
      _title.text = e?.title ?? '';
      _content.text = e?.content ?? '';
      _mood = e?.mood;
      _category = e?.category ?? AppContent.journalCategories.first;
      _tags = List<String>.of(e?.tags ?? const <String>[]);
      _createdAt = e?.createdAt ?? DateTime.now();
      _prompt = widget.prompt;
      _dirty = false;
      _status = _SaveStatus.clean;
      _restoredFrom = null;
    });
    _applying = false;
  }

  // ---------------------------------------------------------------- inputs
  void _nextPrompt() {
    final list = AppContent.reflectionPrompts;
    final current = _prompt == null ? -1 : list.indexOf(_prompt!);
    setState(() => _prompt = list[(current + 1) % list.length]);
    Haptics.light();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _createdAt,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked == null) return;
    setState(() {
      _createdAt = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _createdAt.hour,
        _createdAt.minute,
      );
      _changed();
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_createdAt),
    );
    if (picked == null) return;
    setState(() {
      _createdAt = DateTime(
        _createdAt.year,
        _createdAt.month,
        _createdAt.day,
        picked.hour,
        picked.minute,
      );
      _changed();
    });
  }

  void _openDetails() {
    FocusScope.of(context).unfocus();
    showEntryDetailsSheet(
      context,
      mood: _mood,
      category: _category,
      tags: _tags,
      onMood: (m) => setState(() {
        _mood = m;
        _changed();
      }),
      onCategory: (c) => setState(() {
        _category = c;
        _changed();
      }),
      onTags: (t) => setState(() {
        _tags = t;
        _changed();
      }),
    );
  }

  // ---------------------------------------------------------------- leaving
  Future<void> _close() async {
    final hasWriting = _currentDraft().hasWriting;
    if (!_dirty || (!_isEditing && !hasWriting)) {
      _draftTimer?.cancel();
      if (!_isEditing) await _cubit.discardDraft(_draftKey);
      _leave();
      return;
    }
    final choice = await _askLeave(context, editing: _isEditing);
    if (choice == null || !mounted) return;
    _draftTimer?.cancel();
    if (choice == _LeaveChoice.discard) {
      await _cubit.discardDraft(_draftKey);
    } else {
      final kept = await _keepDraftNow();
      if (!kept && mounted) {
        AppSnack.show(
          context,
          "Couldn't keep a draft on this device. Save or copy your writing first.",
          kind: SnackKind.error,
        );
        return;
      }
      if (mounted) {
        AppSnack.show(
          context,
          'Draft kept. It will be here when you come back.',
        );
      }
    }
    _leave();
  }

  void _leave() {
    if (!mounted) return;
    _dirty = false;
    setState(() => _leaving = true);
    Navigator.of(context).pop();
  }

  // ---------------------------------------------------------------- saving
  Future<void> _save() async {
    if (_saving) return;
    if (_title.text.trim().isEmpty) {
      Haptics.medium();
      setState(() => _titleMissing = true);
      _titleFocus.requestFocus();
      AppSnack.show(
        context,
        'Please give your entry a title before saving.',
        kind: SnackKind.error,
      );
      return;
    }
    final content = _content.text.trim();
    if (content.isEmpty) {
      Haptics.medium();
      AppSnack.show(
        context,
        'Write a few words first, then save.',
        kind: SnackKind.error,
      );
      return;
    }
    FocusScope.of(context).unfocus();
    _draftTimer?.cancel();
    // Keep a copy on the device first, so a failed save loses nothing.
    if (_dirty) await _keepDraftNow();
    if (!mounted) return;
    setState(() => _status = _SaveStatus.saving);
    final entry = JournalEntry(
      id: _id,
      title: _title.text.trim(),
      content: content,
      createdAt: _createdAt,
      updatedAt: DateTime.now(),
      mood: _mood,
      category: _category,
      tags: List<String>.of(_tags),
    );
    final bool synced;
    try {
      synced = await _cubit.save(entry, draftKey: _draftKey);
    } catch (_) {
      if (!mounted) return;
      Haptics.medium();
      setState(() => _status = _SaveStatus.failed);
      AppSnack.show(
        context,
        "Couldn't save just now. Your writing is kept on this device.",
        kind: SnackKind.error,
        actionLabel: 'Retry',
        onAction: () {
          if (mounted) _save();
        },
      );
      return;
    }
    if (!mounted) return;
    Haptics.success();
    AppSnack.show(
      context,
      synced
          ? 'Entry saved'
          : "Saved on this device. It will sync when you're back online.",
      kind: SnackKind.success,
    );
    _leave();
  }

  Future<void> _delete() async {
    final entry = widget.entry;
    if (entry == null) return;
    final ok = await confirmDeleteEntry(context);
    if (!ok || !mounted) return;
    _draftTimer?.cancel();
    // The unsaved edits go with the entry (Undo brings back the saved one).
    _dirty = false;
    final deleting = deleteJournalEntry(context, entry);
    // Back past the entry's own page, which no longer has anything to show.
    AppRouter.popToRoot(context);
    await deleting;
  }

  // ---------------------------------------------------------------- build
  int get _words {
    final t = _content.text.trim();
    return t.isEmpty ? 0 : t.split(RegExp(r'\s+')).length;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = context.text;
    final bottomInset = MediaQuery.of(context).padding.bottom;

    return PopScope(
      canPop: !_dirty || _leaving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: ScreenScaffold(
        title: _isEditing ? 'Edit entry' : 'New entry',
        subtitleWidget: _StatusLine(status: _status, editing: _isEditing),
        onBack: _close,
        actions: [
          AppButton(
            label: 'Save',
            compact: true,
            expand: false,
            loading: _saving,
            onPressed: _save,
          ),
        ],
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.fromLTRB(
            AppSpacing.screen,
            8,
            AppSpacing.screen,
            32 + bottomInset,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_restoredFrom != null) ...[
                    _RestoredBanner(
                      savedAt: _restoredFrom!,
                      editing: _isEditing,
                      onStartOver: _startOver,
                      onDismiss: () => setState(() => _restoredFrom = null),
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (_prompt != null) ...[
                    _PromptCard(
                      prompt: _prompt!,
                      onNext: _nextPrompt,
                      onClose: () => setState(() => _prompt = null),
                    ),
                    const SizedBox(height: 16),
                  ],
                  // The same glass card as the writing area below, so the
                  // title reads as part of the entry, not a separate form.
                  // Tapping anywhere on the card puts the cursor in it.
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    excludeFromSemantics: true,
                    onTap: _titleFocus.requestFocus,
                    child: SoftCard(
                      muted: true,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 14,
                      ),
                      borderColor: _titleMissing
                          ? p.danger.withValues(alpha: 0.6)
                          : null,
                      child: TextField(
                        key: const ValueKey('journal-title'),
                        controller: _title,
                        focusNode: _titleFocus,
                        textCapitalization: TextCapitalization.sentences,
                        textInputAction: TextInputAction.next,
                        style: text.headlineMedium,
                        cursorColor: p.primary,
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          isCollapsed: true,
                          hintText: 'Give it a title',
                          hintStyle: text.headlineMedium?.copyWith(
                            color: _titleMissing
                                ? p.danger.withValues(alpha: 0.7)
                                : p.textSecondary.withValues(alpha: 0.45),
                          ),
                        ),
                      ),
                    ),
                  ),
                  AnimatedSize(
                    duration: AppMotion.fast,
                    curve: AppMotion.smooth,
                    alignment: Alignment.topLeft,
                    child: _titleMissing
                        ? Padding(
                            padding: const EdgeInsets.fromLTRB(6, 8, 0, 0),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.error_outline_rounded,
                                  size: 16,
                                  color: p.danger,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'A title is required to save this entry.',
                                    style: text.bodySmall?.copyWith(
                                      color: p.danger,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        : const SizedBox(width: double.infinity),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Semantics(
                        label: 'Entry date, ${AppDates.longDate(_createdAt)}',
                        hint: 'Change the date',
                        button: true,
                        excludeSemantics: true,
                        onTap: _pickDate,
                        child: TagChip(
                          label: AppDates.longDate(_createdAt),
                          icon: Icons.calendar_today_rounded,
                          small: true,
                          onTap: _pickDate,
                        ),
                      ),
                      Semantics(
                        label: 'Entry time, ${AppDates.time(_createdAt)}',
                        hint: 'Change the time',
                        button: true,
                        excludeSemantics: true,
                        onTap: _pickTime,
                        child: TagChip(
                          label: AppDates.time(_createdAt),
                          icon: Icons.schedule_rounded,
                          small: true,
                          onTap: _pickTime,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SoftCard(
                    muted: true,
                    padding: const EdgeInsets.all(18),
                    child: TextField(
                      controller: _content,
                      minLines: 12,
                      maxLines: null,
                      keyboardType: TextInputType.multiline,
                      textCapitalization: TextCapitalization.sentences,
                      style: text.bodyLarge?.copyWith(height: 1.55),
                      cursorColor: p.primary,
                      // Keep the line being typed well clear of the keyboard.
                      scrollPadding: const EdgeInsets.only(bottom: 120),
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        isCollapsed: true,
                        hintText: "What's on your mind?",
                        hintStyle: text.bodyLarge?.copyWith(
                          color: p.textSecondary.withValues(alpha: 0.55),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(6, 8, 0, 0),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '$_words ${_words == 1 ? 'word' : 'words'}',
                            style: text.bodySmall,
                          ),
                        ),
                        if (_prompt == null && _content.text.trim().isEmpty)
                          AppButton(
                            label: 'Need a prompt?',
                            icon: Icons.lightbulb_outline_rounded,
                            variant: AppButtonVariant.ghost,
                            compact: true,
                            expand: false,
                            onPressed: _nextPrompt,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _DetailsSummary(
                    mood: _mood,
                    category: _category,
                    tags: _tags,
                    onTap: _openDetails,
                  ),
                  if (_isEditing) ...[
                    const SizedBox(height: 28),
                    Center(
                      child: AppButton(
                        label: 'Delete entry',
                        icon: Icons.delete_outline_rounded,
                        variant: AppButtonVariant.ghost,
                        compact: true,
                        expand: false,
                        onPressed: _delete,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "Draft kept on this device", "Saving…", etc. Announced by TalkBack when
/// it changes.
class _StatusLine extends StatelessWidget {
  const _StatusLine({required this.status, required this.editing});

  final _SaveStatus status;
  final bool editing;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (IconData icon, String label, Color color) = switch (status) {
      _SaveStatus.clean => (
        editing ? Icons.cloud_done_outlined : Icons.lock_outline_rounded,
        editing ? 'No changes yet' : 'Private to you',
        p.textSecondary,
      ),
      _SaveStatus.unsaved => (
        Icons.edit_outlined,
        'Unsaved changes',
        p.textSecondary,
      ),
      _SaveStatus.keptOnDevice => (
        Icons.phone_android_rounded,
        'Draft kept on this device',
        p.textSecondary,
      ),
      _SaveStatus.saving => (
        Icons.cloud_upload_outlined,
        'Saving…',
        p.textSecondary,
      ),
      _SaveStatus.failed => (
        Icons.error_outline_rounded,
        'Not saved yet · draft kept on this device',
        p.danger,
      ),
    };
    return Semantics(
      liveRegion: true,
      child: Row(
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              style: context.text.bodySmall?.copyWith(color: color),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class _RestoredBanner extends StatelessWidget {
  const _RestoredBanner({
    required this.savedAt,
    required this.editing,
    required this.onStartOver,
    required this.onDismiss,
  });

  final DateTime savedAt;
  final bool editing;
  final VoidCallback onStartOver;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = context.text;
    final when =
        '${AppDates.relativeDay(savedAt).toLowerCase()} at ${AppDates.time(savedAt)}';
    return SoftCard(
      muted: true,
      padding: const EdgeInsets.fromLTRB(16, 12, 4, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(Icons.history_rounded, size: 20, color: p.plum),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  editing
                      ? 'Picked up your unsaved changes from $when.'
                      : 'Picked up your draft from $when.',
                  style: text.bodyMedium,
                ),
              ),
              IconButton(
                tooltip: 'Hide this note',
                onPressed: onDismiss,
                icon: Icon(
                  Icons.close_rounded,
                  size: 20,
                  color: p.textSecondary,
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 22),
            child: AppButton(
              label: editing ? 'Go back to saved version' : 'Start over',
              variant: AppButtonVariant.ghost,
              compact: true,
              expand: false,
              onPressed: onStartOver,
            ),
          ),
        ],
      ),
    );
  }
}

class _PromptCard extends StatelessWidget {
  const _PromptCard({
    required this.prompt,
    required this.onNext,
    required this.onClose,
  });

  final String prompt;
  final VoidCallback onNext;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SoftCard(
      muted: true,
      padding: const EdgeInsets.fromLTRB(16, 10, 4, 10),
      child: Row(
        children: [
          Icon(Icons.lightbulb_outline_rounded, size: 20, color: p.plum),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              prompt,
              style: context.text.bodyMedium?.copyWith(
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Another prompt',
            onPressed: onNext,
            icon: Icon(Icons.refresh_rounded, color: p.textSecondary),
          ),
          IconButton(
            tooltip: 'Hide prompt',
            onPressed: onClose,
            icon: Icon(Icons.close_rounded, color: p.textSecondary),
          ),
        ],
      ),
    );
  }
}

/// One quiet row summarising mood, category and tags; opens the details
/// sheet.
class _DetailsSummary extends StatelessWidget {
  const _DetailsSummary({
    required this.mood,
    required this.category,
    required this.tags,
    required this.onTap,
  });

  final Mood? mood;
  final String category;
  final List<String> tags;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = context.text;
    final tagText = tags.isEmpty
        ? 'No tags'
        : tags.length <= 2
        ? tags.map((t) => '#$t').join(' ')
        : '#${tags.first} +${tags.length - 1}';
    final semantics = [
      'Entry details',
      mood == null ? 'no mood' : 'mood ${mood!.label}',
      'category $category',
      tags.isEmpty ? 'no tags' : '${tags.length} tags',
    ].join(', ');

    return Semantics(
      button: true,
      label: semantics,
      hint: 'Change mood, category and tags',
      excludeSemantics: true,
      onTap: onTap,
      child: SoftCard(
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 36),
          child: Row(
            children: [
              if (mood != null)
                MoodFace(mood: mood!, size: 30)
              else
                Icon(
                  Icons.add_reaction_outlined,
                  size: 24,
                  color: p.textSecondary,
                ),
              const SizedBox(width: 10),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: mood?.label ?? 'Add mood',
                        style: text.labelMedium,
                      ),
                      TextSpan(text: '  ·  $category  ·  $tagText'),
                    ],
                  ),
                  style: text.bodySmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(Icons.tune_rounded, size: 20, color: p.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}

Future<_LeaveChoice?> _askLeave(BuildContext context, {required bool editing}) {
  return showDialog<_LeaveChoice>(
    context: context,
    builder: (ctx) {
      final p = ctx.palette;
      return Dialog(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 28),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: p.border),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                editing ? 'Leave without saving?' : 'Leave this entry?',
                style: ctx.text.headlineSmall,
              ),
              const SizedBox(height: 10),
              Text(
                'You can keep your writing as a draft on this device and '
                'pick up where you left off.',
                style: ctx.text.bodyMedium?.copyWith(color: p.textSecondary),
              ),
              const SizedBox(height: 22),
              AppButton(
                label: 'Keep draft',
                icon: Icons.bookmark_border_rounded,
                compact: true,
                onPressed: () => Navigator.of(ctx).pop(_LeaveChoice.keepDraft),
              ),
              const SizedBox(height: 10),
              AppButton(
                label: 'Keep writing',
                variant: AppButtonVariant.outline,
                compact: true,
                onPressed: () => Navigator.of(ctx).pop(),
              ),
              const SizedBox(height: 4),
              AppButton(
                label: editing ? 'Discard changes' : 'Discard draft',
                variant: AppButtonVariant.ghost,
                compact: true,
                onPressed: () => Navigator.of(ctx).pop(_LeaveChoice.discard),
              ),
            ],
          ),
        ),
      );
    },
  );
}

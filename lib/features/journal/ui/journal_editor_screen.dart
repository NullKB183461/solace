import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../../../shared/shared.dart';
import '../cubit/journal_cubit.dart';

/// Create or edit an entry. Pass [entry] to edit, [prompt] to start from a prompt.
class JournalEditorScreen extends StatefulWidget {
  const JournalEditorScreen({super.key, this.entry, this.prompt});

  final JournalEntry? entry;
  final String? prompt;

  @override
  State<JournalEditorScreen> createState() => _JournalEditorScreenState();
}

class _JournalEditorScreenState extends State<JournalEditorScreen> {
  late final TextEditingController _title = TextEditingController(
    text: widget.entry?.title ?? '',
  );
  late final TextEditingController _content = TextEditingController(
    text: widget.entry?.content ?? '',
  );
  final _tagInput = TextEditingController();
  final _titleFocus = FocusNode();

  /// Set when saving without a title; cleared as soon as one is typed.
  bool _titleMissing = false;

  late Mood? _mood = widget.entry?.mood;
  late String _category =
      widget.entry?.category ?? AppContent.journalCategories.first;
  late final List<String> _tags = List<String>.of(
    widget.entry?.tags ?? const <String>[],
  );
  late DateTime _createdAt = widget.entry?.createdAt ?? DateTime.now();
  late String? _prompt = widget.prompt;

  bool _saving = false;
  bool _dirty = false;

  bool get _isEditing => widget.entry != null;

  @override
  void initState() {
    super.initState();
    _title.addListener(_onTextChanged);
    _content.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    _title.dispose();
    _content.dispose();
    _tagInput.dispose();
    _titleFocus.dispose();
    super.dispose();
  }

  void _onTextChanged() => setState(() {
    _dirty = true;
    if (_titleMissing && _title.text.trim().isNotEmpty) _titleMissing = false;
  });

  int get _words {
    final t = _content.text.trim();
    return t.isEmpty ? 0 : t.split(RegExp(r'\s+')).length;
  }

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
      _dirty = true;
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
      _dirty = true;
    });
  }

  void _addTag(String raw) {
    final tag = raw
        .trim()
        .toLowerCase()
        .replaceAll('#', '')
        .replaceAll(RegExp(r'\s+'), '-');
    if (tag.isEmpty || _tags.contains(tag) || _tags.length >= 8) return;
    setState(() {
      _tags.add(tag);
      _dirty = true;
    });
    _tagInput.clear();
  }

  Future<void> _close() async {
    if (!_dirty) {
      Navigator.of(context).pop();
      return;
    }
    final discard = await confirmDialog(
      context,
      title: 'Discard changes?',
      message: 'Your edits to this entry will be lost.',
      confirmLabel: 'Discard',
      destructive: true,
    );
    if (discard && mounted) Navigator.of(context).pop();
  }

  Future<void> _save() async {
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
    setState(() => _saving = true);
    final entry = JournalEntry(
      id: widget.entry?.id ?? newId(),
      title: _title.text.trim(),
      content: content,
      createdAt: _createdAt,
      updatedAt: DateTime.now(),
      mood: _mood,
      category: _category,
      tags: List<String>.of(_tags),
    );
    try {
      await context.read<JournalCubit>().save(entry);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      AppSnack.show(
        context,
        "Couldn't save. Please try again.",
        kind: SnackKind.error,
      );
      return;
    }
    if (!mounted) return;
    Haptics.success();
    AppSnack.show(context, 'Entry saved', kind: SnackKind.success);
    Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final entry = widget.entry;
    if (entry == null) return;
    final ok = await confirmDialog(
      context,
      title: 'Delete this entry?',
      message: 'You can undo right after, but it will be gone once the message disappears.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok || !mounted) return;
    final cubit = context.read<JournalCubit>();
    final removed = await cubit.delete(entry.id);
    if (!mounted) return;
    AppSnack.show(
      context,
      'Entry deleted',
      actionLabel: 'Undo',
      onAction: () {
        if (removed != null) cubit.restore(removed);
      },
    );
    AppRouter.popToRoot(context);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = context.text;
    final bottomInset = MediaQuery.of(context).padding.bottom;

    return ScreenScaffold(
      title: _isEditing ? 'Edit entry' : 'New entry',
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_prompt != null) ...[
              SoftCard(
                muted: true,
                padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
                child: Row(
                  children: [
                    Icon(
                      Icons.lightbulb_outline_rounded,
                      size: 20,
                      color: p.plum,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _prompt!,
                        style: text.bodyMedium?.copyWith(
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Another prompt',
                      onPressed: _nextPrompt,
                      icon: Icon(Icons.refresh_rounded, color: p.textSecondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
            TextField(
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
            AnimatedSize(
              duration: AppMotion.fast,
              curve: AppMotion.smooth,
              alignment: Alignment.topLeft,
              child: _titleMissing
                  ? Padding(
                      padding: const EdgeInsets.only(top: 6),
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
                              style: text.bodySmall?.copyWith(color: p.danger),
                            ),
                          ),
                        ],
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                TagChip(
                  label: AppDates.longDate(_createdAt),
                  icon: Icons.calendar_today_rounded,
                  onTap: _pickDate,
                ),
                TagChip(
                  label: AppDates.time(_createdAt),
                  icon: Icons.schedule_rounded,
                  onTap: _pickTime,
                ),
              ],
            ),
            const SizedBox(height: 16),
            SoftCard(
              muted: true,
              padding: const EdgeInsets.all(18),
              child: TextField(
                controller: _content,
                minLines: 9,
                maxLines: null,
                keyboardType: TextInputType.multiline,
                textCapitalization: TextCapitalization.sentences,
                style: text.bodyLarge,
                cursorColor: p.primary,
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
              padding: const EdgeInsets.fromLTRB(6, 8, 6, 0),
              child: Text(
                '$_words ${_words == 1 ? 'word' : 'words'}',
                style: text.bodySmall,
              ),
            ),
            const SizedBox(height: 24),
            Text('How are you feeling?', style: text.labelMedium),
            const SizedBox(height: 14),
            MoodSelector(
              compact: true,
              selected: _mood,
              onChanged: (m) => setState(() {
                _mood = _mood == m ? null : m;
                _dirty = true;
              }),
            ),
            const SizedBox(height: 24),
            Text('Category', style: text.labelMedium),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in AppContent.journalCategories)
                  TagChip(
                    label: c,
                    selected: _category == c,
                    onTap: () => setState(() {
                      _category = c;
                      _dirty = true;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            AppTextField(
              label: 'Tags',
              hint: 'Add a tag, then press enter',
              controller: _tagInput,
              prefixIcon: Icons.tag_rounded,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: _addTag,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in _tags)
                  TagChip(
                    label: '#$t',
                    selected: true,
                    icon: Icons.close_rounded,
                    onTap: () => setState(() {
                      _tags.remove(t);
                      _dirty = true;
                    }),
                  ),
                for (final s
                    in AppContent.suggestedTags
                        .where((s) => !_tags.contains(s))
                        .take(5))
                  TagChip(label: '#$s', onTap: () => _addTag(s)),
              ],
            ),
            if (_isEditing) ...[
              const SizedBox(height: 32),
              AppButton(
                label: 'Delete entry',
                icon: Icons.delete_outline_rounded,
                variant: AppButtonVariant.danger,
                onPressed: _delete,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/core.dart';
import '../../../../data/data.dart';
import '../../../../shared/shared.dart';
import '../../cubit/journal_cubit.dart';

/// Mood, category and tags for an entry, kept out of the writing area.
/// Every change is reported right away, so closing the sheet never loses
/// a choice.
Future<void> showEntryDetailsSheet(
  BuildContext context, {
  required Mood? mood,
  required String category,
  required List<String> tags,
  required ValueChanged<Mood?> onMood,
  required ValueChanged<String> onCategory,
  required ValueChanged<List<String>> onTags,
}) {
  final journal = context.read<JournalCubit>();
  return showSoftSheet<void>(
    context,
    builder: (_) => BlocProvider.value(
      value: journal,
      child: _EntryDetailsSheet(
        mood: mood,
        category: category,
        tags: tags,
        onMood: onMood,
        onCategory: onCategory,
        onTags: onTags,
      ),
    ),
  );
}

class _EntryDetailsSheet extends StatefulWidget {
  const _EntryDetailsSheet({
    required this.mood,
    required this.category,
    required this.tags,
    required this.onMood,
    required this.onCategory,
    required this.onTags,
  });

  final Mood? mood;
  final String category;
  final List<String> tags;
  final ValueChanged<Mood?> onMood;
  final ValueChanged<String> onCategory;
  final ValueChanged<List<String>> onTags;

  @override
  State<_EntryDetailsSheet> createState() => _EntryDetailsSheetState();
}

class _EntryDetailsSheetState extends State<_EntryDetailsSheet> {
  static const _maxTags = 8;

  late Mood? _mood = widget.mood;
  late String _category = widget.category;
  late final List<String> _tags = List<String>.of(widget.tags);
  final _tagInput = TextEditingController();

  @override
  void dispose() {
    _tagInput.dispose();
    super.dispose();
  }

  void _addTag(String raw) {
    final tag = raw
        .trim()
        .toLowerCase()
        .replaceAll('#', '')
        .replaceAll(RegExp(r'\s+'), '-');
    _tagInput.clear();
    if (tag.isEmpty || _tags.contains(tag)) return;
    if (_tags.length >= _maxTags) return;
    setState(() => _tags.add(tag));
    widget.onTags(List<String>.of(_tags));
  }

  void _removeTag(String tag) {
    setState(() => _tags.remove(tag));
    widget.onTags(List<String>.of(_tags));
  }

  /// The person's own tags first, then a few gentle defaults.
  List<String> _suggestions() {
    final used = context.read<JournalCubit>().state.usedTags;
    final seen = <String>{..._tags};
    return [
      ...used,
      ...AppContent.suggestedTags,
    ].where(seen.add).take(6).toList();
  }

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    final p = context.palette;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 16, 22, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Entry details', style: text.headlineSmall),
          const SizedBox(height: 4),
          Text(
            'All optional. Add what helps you find this later.',
            style: text.bodyMedium?.copyWith(color: p.textSecondary),
          ),
          const SizedBox(height: 22),
          Text('How were you feeling?', style: text.labelMedium),
          const SizedBox(height: 12),
          MoodSelector(
            compact: true,
            selected: _mood,
            onChanged: (m) {
              setState(() => _mood = _mood == m ? null : m);
              widget.onMood(_mood);
            },
          ),
          if (_mood != null)
            Align(
              alignment: Alignment.centerRight,
              child: AppButton(
                label: 'Clear mood',
                variant: AppButtonVariant.ghost,
                compact: true,
                expand: false,
                onPressed: () {
                  setState(() => _mood = null);
                  widget.onMood(null);
                },
              ),
            ),
          const SizedBox(height: 18),
          Text('Category', style: text.labelMedium),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in AppContent.journalCategories)
                Semantics(
                  selected: _category == c,
                  child: TagChip(
                    label: c,
                    selected: _category == c,
                    onTap: () {
                      setState(() => _category = c);
                      widget.onCategory(c);
                    },
                  ),
                ),
            ],
          ),
          const SizedBox(height: 22),
          AppTextField(
            label: 'Tags',
            enabled: _tags.length < _maxTags,
            hint: _tags.length < _maxTags
                ? 'Type a tag, then press enter'
                : 'Up to $_maxTags tags. Remove one to add another.',
            controller: _tagInput,
            prefixIcon: Icons.tag_rounded,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: _addTag,
          ),
          const SizedBox(height: 12),
          if (_tags.isNotEmpty) ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in _tags)
                  Semantics(
                    label: 'Remove tag $t',
                    button: true,
                    excludeSemantics: true,
                    onTap: () => _removeTag(t),
                    child: TagChip(
                      label: '#$t',
                      selected: true,
                      icon: Icons.close_rounded,
                      onTap: () => _removeTag(t),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
          ],
          Text(
            'SUGGESTED',
            style: text.labelSmall?.copyWith(letterSpacing: 1.2),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in _suggestions())
                Semantics(
                  label: 'Add tag $s',
                  button: true,
                  excludeSemantics: true,
                  onTap: () => _addTag(s),
                  child: TagChip(label: '#$s', onTap: () => _addTag(s)),
                ),
            ],
          ),
          const SizedBox(height: 24),
          AppButton(
            label: 'Done',
            icon: Icons.check_rounded,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}

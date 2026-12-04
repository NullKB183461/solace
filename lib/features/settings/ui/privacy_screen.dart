import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/core.dart';
import '../../../core/di/app_dependencies.dart';
import '../../../data/data.dart';
import '../../../data/services/file_saver.dart';
import '../../../shared/shared.dart';
import '../../ai_companion/cubit/chat_cubit.dart';
import '../../ai_companion/ui/memories_screen.dart';
import '../../authentication/cubit/auth_cubit.dart';
import '../../home/cubit/quote_cubit.dart';
import '../../mood_tracking/cubit/insight_cubit.dart';
import '../../journal/cubit/journal_cubit.dart';
import '../../mood_tracking/cubit/mood_cubit.dart';
import '../cubit/settings_cubit.dart';
import 'widgets/settings_widgets.dart';

class PrivacyScreen extends StatefulWidget {
  const PrivacyScreen({super.key});

  @override
  State<PrivacyScreen> createState() => _PrivacyScreenState();
}

class _PrivacyScreenState extends State<PrivacyScreen> {
  bool _exporting = false;

  Future<void> _export() async {
    if (_exporting) return;
    final ok = await confirmDialog(
      context,
      title: 'Export your data?',
      message:
          'You get one file with your journal entries, mood check-ins, '
          'conversations with Alex, what Alex remembers, your daily '
          'reflections and settings. You choose where to save it.\n\n'
          "It isn't encrypted: anyone who can open the file can read it, so "
          'keep it somewhere private.',
      confirmLabel: 'Export',
    );
    if (!ok || !mounted) return;
    final deps = context.read<AppDependencies>();
    setState(() => _exporting = true);
    try {
      final data = await deps.accountData.exportAll();
      final now = DateTime.now();
      final day =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-'
          '${now.day.toString().padLeft(2, '0')}';
      final saved = await deps.fileSaver.saveText(
        fileName: 'solace-export-$day.json',
        text: const JsonEncoder.withIndent('  ').convert(data),
      );
      if (saved && mounted) {
        AppSnack.show(context, 'Your data was saved', kind: SnackKind.success);
      }
    } on ExportException catch (e) {
      if (mounted) _exportFailed(e.message);
    } on FileSaveException catch (e) {
      if (mounted) _exportFailed(e.message);
    } catch (_) {
      if (mounted) {
        _exportFailed("Couldn't export your data. Please try again.");
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  void _exportFailed(String message) {
    AppSnack.show(
      context,
      message,
      kind: SnackKind.error,
      actionLabel: 'Retry',
      onAction: () {
        if (mounted) _export();
      },
    );
  }

  Future<void> _deleteAll() async {
    final auth = context.read<AuthCubit>();
    final service = context.read<AppDependencies>().accountData;
    final journal = context.read<JournalCubit>();
    final mood = context.read<MoodCubit>();
    final chat = context.read<ChatCubit>();
    final quote = context.read<QuoteCubit>();
    final insights = context.read<InsightCubit>();
    final deleted = await confirmWithPassword(
      context,
      title: 'Delete all your data?',
      message: 'This permanently deletes:',
      points: const [
        'Every journal entry and mood check-in',
        'All conversations with Alex and everything Alex remembers',
        'Your daily reflections',
        'Unsaved journal drafts on this phone',
      ],
      confirmLabel: 'Delete everything',
      onConfirm: (password) async {
        final wrong = await auth.confirmPassword(password);
        if (wrong != null) return wrong;
        try {
          await service.deleteAllContent();
          return null;
        } catch (_) {
          return "We couldn't delete your data. Check your connection and try "
              'again.';
        }
      },
    );
    if (!deleted) return;
    await journal.discardAllDrafts();
    journal.reset();
    mood.reset();
    quote.reset();
    insights.reset();
    await Future.wait([
      journal.load(),
      mood.load(),
      chat.start(),
      quote.load(),
    ]);
    if (mounted) {
      AppSnack.show(
        context,
        'Your data has been deleted. Your account and settings stay.',
        kind: SnackKind.success,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ScreenScaffold(
      title: 'Privacy',
      child: BlocBuilder<SettingsCubit, SettingsState>(
        builder: (context, s) {
          return ListView(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.screen,
              8,
              AppSpacing.screen,
              24 + MediaQuery.of(context).padding.bottom,
            ),
            children: [
              SettingsGroup(
                title: 'On screen',
                children: [
                  SettingsSwitchTile(
                    icon: Icons.visibility_off_outlined,
                    title: 'Hide entry previews',
                    subtitle:
                        'Show titles only. Journal text, notes, reflections '
                        'and chat previews stay hidden until you open them, '
                        'and notifications leave out details.',
                    value: s.hidePreviews,
                    onChanged: context.read<SettingsCubit>().setHidePreviews,
                  ),
                ],
              ),
              const SizedBox(height: 22),
              SettingsGroup(
                title: 'Alex',
                children: [
                  SettingsTile(
                    icon: Icons.auto_awesome_outlined,
                    title: 'What Alex remembers',
                    subtitle: 'See, correct or delete what Alex keeps in mind',
                    onTap: () => MemoriesScreen.open(context),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              SettingsGroup(
                title: 'Your data',
                children: [
                  SettingsTile(
                    icon: Icons.download_rounded,
                    title: _exporting
                        ? 'Preparing your export...'
                        : 'Export my data',
                    subtitle: 'Everything you have stored, as one file',
                    onTap: _export,
                  ),
                  SettingsTile(
                    icon: Icons.delete_forever_outlined,
                    title: 'Delete all my data',
                    subtitle: 'Entries, check-ins, chats and memories',
                    destructive: true,
                    onTap: _deleteAll,
                  ),
                ],
              ),
              const SizedBox(height: 22),
              const _HowDataIsHandled(),
            ],
          );
        },
      ),
    );
  }
}

/// Plain-language data handling, including what each control does not do.
class _HowDataIsHandled extends StatelessWidget {
  const _HowDataIsHandled();

  @override
  Widget build(BuildContext context) {
    const points = [
      (
        'Your account',
        'Your journal, check-ins, chats and what Alex remembers are stored '
            "in Solace's cloud database under your account. Its security "
            'rules let only you, signed in, read them.',
      ),
      (
        'AI',
        'To reply, Alex sends your message, recent chat and related memories '
            'to an outside AI service. Each night, that day\'s entries, '
            'check-ins and messages are sent the same way to write your '
            'daily reflection. AI can be wrong; treat its replies and '
            'reflections as ideas, not facts.',
      ),
      (
        'This phone',
        'A copy of your data is kept on this phone so Solace works offline. '
            'It is cleared after you sign out. Unsaved journal drafts stay '
            'until you save or discard them, or delete your account.',
      ),
      (
        'Hide entry previews',
        'This only changes what appears on screen and in notifications. '
            'Your data is stored and protected the same way either way.',
      ),
      (
        'Deleting',
        'Deleting removes your data from your Solace account and this phone. '
            "It can't recall files you exported, or text already processed "
            'by the AI service, which handles it under its own policies.',
      ),
    ];
    final text = context.text;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              'HOW YOUR DATA IS HANDLED',
              style: text.labelSmall?.copyWith(letterSpacing: 1.2),
            ),
          ),
          for (final (title, body) in points) ...[
            const SizedBox(height: 12),
            Text(title, style: text.titleSmall),
            const SizedBox(height: 2),
            Text(body, style: text.bodySmall),
          ],
        ],
      ),
    );
  }
}

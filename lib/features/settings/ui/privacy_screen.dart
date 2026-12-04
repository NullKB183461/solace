import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/core.dart';
import '../../../core/di/app_dependencies.dart';
import '../../../shared/shared.dart';
import '../../ai_companion/cubit/chat_cubit.dart';
import '../../home/cubit/quote_cubit.dart';
import '../../mood_tracking/cubit/insight_cubit.dart';
import '../../journal/cubit/journal_cubit.dart';
import '../../mood_tracking/cubit/mood_cubit.dart';
import '../cubit/settings_cubit.dart';
import 'widgets/settings_widgets.dart';

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  Future<void> _export(BuildContext context) async {
    final entries = context.read<JournalCubit>().state.entries;
    if (entries.isEmpty) {
      AppSnack.show(context, 'There is nothing to export yet.');
      return;
    }
    final ordered = entries.toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    final out = StringBuffer('Solace journal export\n');
    for (final e in ordered) {
      out
        ..writeln('\n----------------------------')
        ..writeln(e.displayTitle)
        ..writeln(
          '${AppDates.longDate(e.createdAt)} ${AppDates.time(e.createdAt)}',
        )
        ..writeln(
          e.mood == null
              ? e.category
              : '${e.category} · feeling ${e.mood!.label.toLowerCase()}',
        )
        ..writeln()
        ..writeln(e.content);
    }
    await Clipboard.setData(ClipboardData(text: out.toString()));
    if (context.mounted) {
      AppSnack.show(
        context,
        'Copied ${entries.length} ${entries.length == 1 ? 'entry' : 'entries'} to your clipboard',
        kind: SnackKind.success,
      );
    }
  }

  Future<void> _deleteAll(BuildContext context) async {
    final ok = await confirmDialog(
      context,
      title: 'Delete all your data?',
      message:
          'This permanently removes every journal entry, mood check-in, '
          'conversation and everything Alex remembers about you.',
      confirmLabel: 'Delete everything',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    final service = context.read<AppDependencies>().accountData;
    final journal = context.read<JournalCubit>();
    final mood = context.read<MoodCubit>();
    final chat = context.read<ChatCubit>();
    final quote = context.read<QuoteCubit>();
    final insights = context.read<InsightCubit>();
    try {
      await service.deleteAllContent();
    } catch (_) {
      if (context.mounted) {
        AppSnack.show(
          context,
          "We couldn't delete your data. Check your connection and try again.",
          kind: SnackKind.error,
        );
      }
      return;
    }
    // Unsaved journal drafts on this device go too.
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
    if (context.mounted) {
      AppSnack.show(
        context,
        'Your data has been deleted',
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
                    subtitle: 'Show only titles in lists, so nobody reads over your shoulder',
                    value: s.hidePreviews,
                    onChanged: context.read<SettingsCubit>().setHidePreviews,
                  ),
                ],
              ),
              const SizedBox(height: 22),
              SettingsGroup(
                title: 'Your data',
                children: [
                  SettingsTile(
                    icon: Icons.ios_share_rounded,
                    title: 'Export my journal',
                    subtitle: 'Copy every entry as plain text',
                    onTap: () => _export(context),
                  ),
                  SettingsTile(
                    icon: Icons.delete_forever_outlined,
                    title: 'Delete all my data',
                    subtitle: 'Entries, check-ins and conversations',
                    destructive: true,
                    onTap: () => _deleteAll(context),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  'Your data is stored in your private account and only you can access it. '
                  'Alex keeps short notes about things you share so it can remember them in '
                  'later chats; deleting your data removes those too.',
                  style: context.text.bodySmall,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

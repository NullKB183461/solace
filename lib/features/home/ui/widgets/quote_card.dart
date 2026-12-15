import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/core.dart';
import '../../../../data/data.dart';
import '../../../../shared/shared.dart';
import '../../../journal/ui/journal_editor_screen.dart';
import '../../cubit/quote_cubit.dart';

/// Daily Reflection Quote (API Ninjas via the backend). The same quote stays
/// for its whole 24-hour cycle; offline it shows the saved quote.
///
/// Fills the height it is given: the text grows or shrinks a little to suit,
/// then ends in an ellipsis. Tapping the card always opens the whole quote.
class QuoteCard extends StatelessWidget {
  const QuoteCard({super.key, this.compact = false});

  /// Smaller padding, no illustration or button (the sheet has the button).
  final bool compact;

  /// The least height that still reads well at this text [scale].
  static double minHeight(double scale, {required bool compact}) =>
      compact ? 40 + 84 * scale : 70 + 94 * scale;

  static void _write(BuildContext context, DailyQuote? quote) =>
      AppRouter.push(
        context,
        JournalEditorScreen(
          prompt: quote == null
              ? AppContent.reflectionPrompts.first
              : 'Reflecting on "${quote.quote}"'
                    '${quote.hasAuthor ? ' (${quote.author})' : ''}',
        ),
      );

  static Future<void> _openFull(
    BuildContext context, {
    required String text,
    required DailyQuote? quote,
    required String? note,
  }) async {
    Haptics.light();
    final write = await showSoftSheet<bool>(
      context,
      builder: (sheet) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _Label(),
            const SizedBox(height: 14),
            Text(
              '“$text”',
              style: sheet.text.headlineSmall?.copyWith(
                fontStyle: FontStyle.italic,
                height: 1.3,
              ),
            ),
            if (quote?.hasAuthor ?? false) ...[
              const SizedBox(height: 10),
              Text(
                '— ${quote!.author}',
                style: sheet.text.bodyMedium?.copyWith(
                  color: sheet.palette.textSecondary,
                ),
              ),
            ],
            if (note != null) ...[
              const SizedBox(height: 10),
              Text(note, style: sheet.text.bodySmall),
            ],
            const SizedBox(height: 20),
            AppButton(
              label: 'Write about this',
              icon: Icons.edit_rounded,
              onPressed: () => Navigator.of(sheet).pop(true),
            ),
          ],
        ),
      ),
    );
    if (write == true && context.mounted) _write(context, quote);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final state = context.watch<QuoteCubit>().state;
    final quote = state.quote;
    final loading = quote == null && state.status == LoadStatus.loading;

    String? note;
    if (quote?.origin == QuoteOrigin.stale) {
      note = "You're offline, so this is your last saved quote.";
    } else if (quote?.origin == QuoteOrigin.fallback ||
        (quote == null && state.status == LoadStatus.error)) {
      note = "Couldn't load today's quote, so here's one to sit with.";
    }
    final text = quote?.quote ?? AppContent.quotes.first;
    final author = quote?.hasAuthor ?? false ? quote!.author : null;

    void open() => _openFull(context, text: text, quote: quote, note: note);

    return SoftCard(
      onTap: loading ? null : open,
      padding: EdgeInsets.zero,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          p.accent.withValues(alpha: p.isDark ? 0.35 : 0.45),
          p.moonGlow.withValues(alpha: p.isDark ? 0.10 : 0.55),
        ],
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Decorative only: painted first, so it sits behind the text.
          if (!compact)
            const Positioned(
              right: 14,
              top: 8,
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: SoftIllustration(
                    kind: IllustrationKind.moonCloud,
                    size: 78,
                  ),
                ),
              ),
            ),
          Padding(
            padding: compact
                ? const EdgeInsets.fromLTRB(16, 12, 16, 12)
                : const EdgeInsets.fromLTRB(20, 18, 20, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _Label(),
                SizedBox(height: compact ? 6 : 10),
                Expanded(
                  child: loading
                      ? const _QuoteSkeleton()
                      : Semantics(
                          button: true,
                          hint: 'Opens the whole quote',
                          label: [
                            text,
                            ?author,
                            ?note,
                          ].join('. '),
                          excludeSemantics: true,
                          onTap: open,
                          child: AnimatedSwitcher(
                            duration: AppMotion.medium,
                            child: _FittedQuote(key: ValueKey(text), text: text),
                          ),
                        ),
                ),
                if (compact)
                  ExcludeSemantics(child: _Author(author: author, note: note))
                else
                  Row(
                    children: [
                      Expanded(
                        child: ExcludeSemantics(
                          child: _Author(author: author, note: note),
                        ),
                      ),
                      AppButton(
                        label: 'Write about this',
                        icon: Icons.edit_rounded,
                        variant: AppButtonVariant.ghost,
                        compact: true,
                        expand: false,
                        onPressed: loading ? null : () => _write(context, quote),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      children: [
        Icon(Icons.nightlight_round, size: 16, color: p.plum),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            "TODAY'S REFLECTION",
            style: context.text.labelSmall?.copyWith(
              color: p.plum,
              letterSpacing: 1.3,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _Author extends StatelessWidget {
  const _Author({required this.author, required this.note});

  final String? author;

  /// Why this isn't today's quote; shown in full when the card is opened.
  final String? note;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      children: [
        if (note != null) ...[
          Icon(Icons.cloud_off_rounded, size: 14, color: p.textSecondary),
          const SizedBox(width: 6),
        ],
        Expanded(
          child: Text(
            author == null ? '' : '— $author',
            style: context.text.bodySmall,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

/// The quote at the largest size that fits, else with an ellipsis.
class _FittedQuote extends StatelessWidget {
  const _FittedQuote({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final base = context.text.headlineSmall!.copyWith(
      fontStyle: FontStyle.italic,
      height: 1.2,
      // Dark mode: a tight outline and a soft halo keep the light text
      // legible over the moon and sparkles.
      shadows: p.isDark
          ? [
              Shadow(color: p.skyTop.withValues(alpha: 0.95), blurRadius: 3),
              Shadow(color: p.skyTop.withValues(alpha: 0.85), blurRadius: 12),
            ]
          : null,
    );
    final scaler = MediaQuery.textScalerOf(context);
    final size = base.fontSize ?? 24;
    final shown = '“$text”';
    return LayoutBuilder(
      builder: (context, box) {
        var style = base;
        var maxLines = 1;
        for (final factor in const [1.3, 1.15, 1.0, 0.88, 0.78]) {
          style = base.copyWith(fontSize: size * factor);
          final painter = TextPainter(
            text: TextSpan(text: shown, style: style),
            textDirection: Directionality.of(context),
            textScaler: scaler,
          )..layout(maxWidth: box.maxWidth);
          final line = painter.preferredLineHeight;
          final fits = painter.height <= box.maxHeight;
          painter.dispose();
          maxLines = (box.maxHeight / line).floor().clamp(1, 12);
          if (fits) break;
        }
        return Align(
          alignment: Alignment.centerLeft,
          child: Text(
            shown,
            style: style,
            maxLines: maxLines,
            overflow: TextOverflow.ellipsis,
          ),
        );
      },
    );
  }
}

class _QuoteSkeleton extends StatelessWidget {
  const _QuoteSkeleton();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: "Loading today's quote",
      child: const Shimmer(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SkeletonBox(height: 14),
            SizedBox(height: 10),
            SkeletonBox(width: 180, height: 14),
          ],
        ),
      ),
    );
  }
}

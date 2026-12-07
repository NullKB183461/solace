import 'package:flutter/material.dart';

import '../../../../core/core.dart';

/// Live help while choosing a password: a strength meter, the rules (ticked
/// off as they're met) and optional ways to make it stronger. It only
/// suggests; it never changes what was typed. The rules come from
/// [PasswordCheck], the same source as the form's validator.
class PasswordGuide extends StatelessWidget {
  const PasswordGuide({super.key, required this.password});

  final String password;

  @override
  Widget build(BuildContext context) {
    final check = PasswordCheck(password);
    final text = context.text;
    final symbols = PasswordCheck.exampleSymbols.join(' ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _StrengthMeter(strength: check.strength),
        const SizedBox(height: 12),
        _Heading('Required'),
        _Rule(
          met: check.longEnough,
          label: 'At least ${PasswordCheck.minLength} characters',
        ),
        _Rule(met: check.lettersAndNumbers, label: 'Letters and numbers'),
        const SizedBox(height: 10),
        _Heading('Make it stronger (optional)'),
        _Rule(
          met: check.hasSymbol,
          optional: true,
          label: 'Add a symbol, like $symbols',
          spokenLabel: 'Add a symbol, like ! @ # dollar % or &',
        ),
        _Rule(
          met: check.long,
          optional: true,
          label: 'Use ${PasswordCheck.strongLength} or more characters',
        ),
        const SizedBox(height: 6),
        Text(
          'Tip: a short phrase of unrelated words is easy to remember and '
          'hard to guess. Add a number and a symbol to it.',
          style: text.bodySmall,
        ),
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Semantics(
        header: true,
        child: Text(
          label.toUpperCase(),
          style: context.text.labelSmall?.copyWith(letterSpacing: 1.1),
        ),
      ),
    );
  }
}

class _Rule extends StatelessWidget {
  const _Rule({
    required this.met,
    required this.label,
    this.optional = false,
    this.spokenLabel,
  });

  final bool met;
  final String label;
  final bool optional;

  /// What a screen reader says, when [label] has characters it would skip.
  final String? spokenLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final status = met ? 'done' : (optional ? 'optional' : 'not yet');
    return Semantics(
      label: '${spokenLabel ?? label}, $status',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            AnimatedSwitcher(
              duration: AppMotion.fast,
              transitionBuilder: (child, animation) =>
                  ScaleTransition(scale: animation, child: child),
              child: Icon(
                met
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                key: ValueKey(met),
                size: 18,
                color: met ? p.success : p.textSecondary,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: context.text.bodySmall?.copyWith(
                  color: met ? p.textPrimary : p.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Four segments that fill as the password gets stronger.
class _StrengthMeter extends StatelessWidget {
  const _StrengthMeter({required this.strength});

  /// 0 to 4, from [PasswordCheck.strength].
  final int strength;

  static const _labels = ['', 'Too weak', 'Okay', 'Strong', 'Very strong'];

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color = switch (strength) {
      1 => p.danger,
      2 => p.gold,
      _ => p.success,
    };
    final label = _labels[strength];
    return Row(
      children: [
        for (var i = 0; i < 4; i++)
          Expanded(
            child: AnimatedContainer(
              duration: AppMotion.medium,
              height: 5,
              margin: EdgeInsets.only(right: i == 3 ? 0 : 6),
              decoration: BoxDecoration(
                color: i < strength ? color : p.border,
                borderRadius: BorderRadius.circular(5),
              ),
            ),
          ),
        const SizedBox(width: 12),
        SizedBox(
          width: 92,
          child: Semantics(
            liveRegion: true,
            label: label.isEmpty ? null : 'Password strength: $label',
            excludeSemantics: true,
            child: Text(
              label,
              style: context.text.labelSmall,
              textAlign: TextAlign.right,
            ),
          ),
        ),
      ],
    );
  }
}

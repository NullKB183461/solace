import 'package:flutter/material.dart';

import '../../core/core.dart';
import '../widgets/app_button.dart';
import '../widgets/app_text_field.dart';

/// Asks for the account password before an irreversible action, and runs
/// it. [points] spell out exactly what will happen. [onConfirm] gets the
/// password and returns an error message (shown in the dialog, which stays
/// open so the person can fix it) or null when done.
///
/// Resolves to true only when [onConfirm] succeeded.
Future<bool> confirmWithPassword(
  BuildContext context, {
  required String title,
  required String message,
  List<String> points = const [],
  required String confirmLabel,
  required Future<String?> Function(String password) onConfirm,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _PasswordConfirmDialog(
      title: title,
      message: message,
      points: points,
      confirmLabel: confirmLabel,
      onConfirm: onConfirm,
    ),
  );
  return result ?? false;
}

class _PasswordConfirmDialog extends StatefulWidget {
  const _PasswordConfirmDialog({
    required this.title,
    required this.message,
    required this.points,
    required this.confirmLabel,
    required this.onConfirm,
  });

  final String title;
  final String message;
  final List<String> points;
  final String confirmLabel;
  final Future<String?> Function(String password) onConfirm;

  @override
  State<_PasswordConfirmDialog> createState() => _PasswordConfirmDialogState();
}

class _PasswordConfirmDialogState extends State<_PasswordConfirmDialog> {
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _password.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    final password = _password.text;
    if (password.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await widget.onConfirm(password);
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(true);
      return;
    }
    Haptics.medium();
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = context.text;
    return PopScope(
      // Once it has started, closing the dialog wouldn't stop it.
      canPop: !_busy,
      child: Dialog(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: p.border),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.title, style: text.headlineSmall),
              const SizedBox(height: 10),
              Text(
                widget.message,
                style: text.bodyMedium?.copyWith(color: p.textSecondary),
              ),
              if (widget.points.isNotEmpty) ...[
                const SizedBox(height: 10),
                for (final point in widget.points)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 7, right: 10),
                          child: Container(
                            width: 5,
                            height: 5,
                            decoration: BoxDecoration(
                              color: p.textSecondary,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            point,
                            style: text.bodyMedium?.copyWith(
                              color: p.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
              const SizedBox(height: 18),
              AppTextField(
                label: 'Your password',
                controller: _password,
                obscure: true,
                autofocus: true,
                enabled: !_busy,
                autofillHints: const [AutofillHints.password],
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _confirm(),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Semantics(
                  liveRegion: true,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        size: 18,
                        color: p.danger,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _error!,
                          style: text.bodyMedium?.copyWith(color: p.danger),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: 'Cancel',
                      compact: true,
                      variant: AppButtonVariant.outline,
                      onPressed: _busy
                          ? null
                          : () => Navigator.of(context).pop(false),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: AppButton(
                      label: widget.confirmLabel,
                      compact: true,
                      variant: AppButtonVariant.danger,
                      loading: _busy,
                      onPressed: _password.text.isEmpty ? null : _confirm,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/core.dart';
import '../../../shared/shared.dart';
import '../cubit/auth_cubit.dart';
import 'widgets/auth_layout.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();

  /// Off until a submit finds a mistake; then each field re-checks as it
  /// changes, so a fixed field's message goes away straight away.
  var _autovalidate = AutovalidateMode.disabled;
  final _email = TextEditingController();
  bool _loading = false;
  bool _sent = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) {
      setState(() => _autovalidate = AutovalidateMode.onUserInteraction);
      Haptics.medium();
      return;
    }
    setState(() => _loading = true);
    final error = await context.read<AuthCubit>().sendPasswordReset(
      _email.text,
    );
    if (!mounted) return;
    setState(() {
      _loading = false;
      _error = error;
      _sent = error == null;
    });
    if (error == null) Haptics.success();
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      showBack: true,
      title: 'Reset your password',
      subtitle:
          "Enter your email and we'll send you a link to choose a new one.",
      child: AnimatedSwitcher(
        duration: AppMotion.slow,
        switchInCurve: Curves.easeOut,
        child: _sent ? _SentView(email: _email.text.trim()) : _form(),
      ),
    );
  }

  Widget _form() {
    return Form(
      key: _formKey,
      autovalidateMode: _autovalidate,
      child: Column(
        key: const ValueKey('form'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppTextField(
            label: 'Email',
            hint: 'you@example.com',
            controller: _email,
            prefixIcon: Icons.mail_outline_rounded,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            validator: Validators.email,
            onFieldSubmitted: (_) => _submit(),
            enabled: !_loading,
          ),
          const SizedBox(height: 24),
          FormErrorBanner(message: _error),
          AppButton(
            label: 'Send reset link',
            loading: _loading,
            onPressed: _submit,
          ),
        ],
      ),
    );
  }
}

class _SentView extends StatelessWidget {
  const _SentView({required this.email});

  final String email;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      key: const ValueKey('sent'),
      children: [
        SoftCard(
          child: Column(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: p.success.withValues(alpha: 0.16),
                ),
                child: Icon(
                  Icons.mark_email_read_rounded,
                  size: 30,
                  color: p.success,
                ),
              ),
              const SizedBox(height: 16),
              Text('Check your inbox', style: context.text.headlineSmall),
              const SizedBox(height: 8),
              Text(
                'If an account exists for $email, a reset link is on its way. '
                '(This is a preview, so no email is actually sent.)',
                textAlign: TextAlign.center,
                style: context.text.bodyMedium?.copyWith(
                  color: p.textSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        AppButton(
          label: 'Back to sign in',
          variant: AppButtonVariant.soft,
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ],
    );
  }
}

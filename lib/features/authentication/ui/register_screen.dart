import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/core.dart';
import '../../../shared/shared.dart';
import '../../ai_companion/cubit/chat_cubit.dart';
import '../../journal/cubit/journal_cubit.dart';
import '../../mood_tracking/cubit/mood_cubit.dart';
import '../cubit/auth_cubit.dart';
import 'widgets/auth_layout.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) {
      Haptics.medium();
      return;
    }
    setState(() => _loading = true);
    final error = await context.read<AuthCubit>().register(
      _name.text,
      _email.text,
      _password.text,
    );
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _loading = false;
        _error = error;
      });
      Haptics.medium();
      return;
    }
    // A brand-new account starts with an empty journal.
    context.read<JournalCubit>().clearAll();
    context.read<MoodCubit>().clearAll();
    context.read<ChatCubit>().clearAll();
    Haptics.success();
    AppRouter.popToRoot(context);
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      showBack: true,
      title: 'Create your space',
      subtitle: 'A private place for your thoughts. It only takes a moment.',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppTextField(
              label: 'Name',
              hint: 'What should we call you?',
              controller: _name,
              prefixIcon: Icons.person_outline_rounded,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.givenName],
              validator: Validators.name,
              enabled: !_loading,
            ),
            const SizedBox(height: 18),
            AppTextField(
              label: 'Email',
              hint: 'you@example.com',
              controller: _email,
              prefixIcon: Icons.mail_outline_rounded,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.email],
              validator: Validators.email,
              enabled: !_loading,
            ),
            const SizedBox(height: 18),
            AppTextField(
              label: 'Password',
              hint: 'At least 8 characters',
              controller: _password,
              prefixIcon: Icons.lock_outline_rounded,
              obscure: true,
              textInputAction: TextInputAction.next,
              validator: Validators.newPassword,
              onChanged: (_) => setState(() {}),
              enabled: !_loading,
            ),
            const SizedBox(height: 10),
            _StrengthMeter(password: _password.text),
            const SizedBox(height: 18),
            AppTextField(
              label: 'Confirm password',
              hint: 'Type it again',
              controller: _confirm,
              prefixIcon: Icons.lock_outline_rounded,
              obscure: true,
              textInputAction: TextInputAction.done,
              validator: Validators.matches(() => _password.text),
              onFieldSubmitted: (_) => _submit(),
              enabled: !_loading,
            ),
            const SizedBox(height: 24),
            FormErrorBanner(message: _error),
            AppButton(
              label: 'Create account',
              loading: _loading,
              onPressed: _submit,
            ),
            const SizedBox(height: 16),
            Center(
              child: Text(
                'Your entries stay on this device in this preview.',
                style: context.text.bodySmall,
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Four-segment bar that fills as the password gets stronger.
class _StrengthMeter extends StatelessWidget {
  const _StrengthMeter({required this.password});

  final String password;

  int get _score {
    var score = 0;
    if (password.length >= 8) score++;
    if (RegExp(r'[A-Za-z]').hasMatch(password) &&
        RegExp(r'\d').hasMatch(password))
      score++;
    if (password.length >= 12) score++;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(password)) score++;
    return score;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final score = _score;
    final labels = [
      'Too short',
      'Getting there',
      'Good',
      'Strong',
      'Very strong',
    ];
    final colors = [p.danger, p.gold, p.gold, p.success, p.success];
    return Row(
      children: [
        for (var i = 0; i < 4; i++)
          Expanded(
            child: AnimatedContainer(
              duration: AppMotion.medium,
              height: 5,
              margin: EdgeInsets.only(right: i == 3 ? 0 : 6),
              decoration: BoxDecoration(
                color: password.isNotEmpty && i < score
                    ? colors[score]
                    : p.border,
                borderRadius: BorderRadius.circular(5),
              ),
            ),
          ),
        const SizedBox(width: 12),
        SizedBox(
          width: 92,
          child: Text(
            password.isEmpty ? '' : labels[score],
            style: context.text.labelSmall,
            textAlign: TextAlign.right,
          ),
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/core.dart';
import '../../../shared/shared.dart';
import '../cubit/auth_cubit.dart';
import 'widgets/auth_layout.dart';
import 'widgets/password_guide.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();

  /// Off until a submit finds a mistake; then each field re-checks as it
  /// changes, so a fixed field's message goes away straight away.
  var _autovalidate = AutovalidateMode.disabled;
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _passwordFocus = FocusNode();
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // The password guide opens when the field is focused.
    _passwordFocus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    _passwordFocus.dispose();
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
    // The session listener in app.dart loads the new account's (empty) data.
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
        autovalidateMode: _autovalidate,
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
              focusNode: _passwordFocus,
              prefixIcon: Icons.lock_outline_rounded,
              obscure: true,
              textInputAction: TextInputAction.next,
              validator: Validators.newPassword,
              onChanged: (_) => setState(() {}),
              enabled: !_loading,
            ),
            AnimatedSize(
              duration: AppMotion.medium,
              curve: AppMotion.smooth,
              alignment: Alignment.topCenter,
              child: _passwordFocus.hasFocus || _password.text.isNotEmpty
                  ? Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: PasswordGuide(password: _password.text),
                    )
                  : const SizedBox(width: double.infinity),
            ),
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
                'Your journal is private to your account and synced securely.',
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

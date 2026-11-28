import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/core.dart';
import '../../../shared/shared.dart';
import '../cubit/auth_cubit.dart';
import 'forgot_password_screen.dart';
import 'register_screen.dart';
import 'widgets/auth_layout.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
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
    final error = await context.read<AuthCubit>().signIn(
      _email.text,
      _password.text,
    );
    if (!mounted) return;
    setState(() {
      _loading = false;
      _error = error;
    });
    if (error != null) Haptics.medium();
  }

  void _useDemo() {
    _email.text = AppConfig.demoEmail;
    _password.text = AppConfig.demoPassword;
    _submit();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return AuthLayout(
      title: 'Welcome back',
      subtitle: 'Sign in to pick up where you left off.',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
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
              hint: 'Your password',
              controller: _password,
              prefixIcon: Icons.lock_outline_rounded,
              obscure: true,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.password],
              validator: Validators.passwordRequired,
              onFieldSubmitted: (_) => _submit(),
              enabled: !_loading,
            ),
            Align(
              alignment: Alignment.centerRight,
              child: AppButton(
                label: 'Forgot password?',
                variant: AppButtonVariant.ghost,
                compact: true,
                expand: false,
                onPressed: _loading
                    ? null
                    : () =>
                          AppRouter.push(context, const ForgotPasswordScreen()),
              ),
            ),
            const SizedBox(height: 4),
            FormErrorBanner(message: _error),
            AppButton(label: 'Sign in', loading: _loading, onPressed: _submit),
            const SizedBox(height: 14),
            AppButton(
              label: 'Try the demo account',
              icon: Icons.auto_awesome_rounded,
              variant: AppButtonVariant.soft,
              onPressed: _loading ? null : _useDemo,
            ),
            const SizedBox(height: 28),
            Center(
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'New to Solace? ',
                    style: context.text.bodyMedium?.copyWith(
                      color: p.textSecondary,
                    ),
                  ),
                  GestureDetector(
                    onTap: _loading
                        ? null
                        : () => AppRouter.push(context, const RegisterScreen()),
                    child: Text(
                      'Create an account',
                      style: context.text.labelMedium?.copyWith(
                        color: p.accentText,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

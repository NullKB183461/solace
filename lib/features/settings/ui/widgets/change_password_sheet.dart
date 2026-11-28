import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/core.dart';
import '../../../../shared/shared.dart';
import '../../../authentication/cubit/auth_cubit.dart';
import '../../../authentication/ui/widgets/auth_layout.dart';

class ChangePasswordSheet extends StatefulWidget {
  const ChangePasswordSheet({super.key});

  @override
  State<ChangePasswordSheet> createState() => _ChangePasswordSheetState();
}

class _ChangePasswordSheetState extends State<ChangePasswordSheet> {
  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      Haptics.medium();
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final error = await context.read<AuthCubit>().changePassword(
      _current.text,
      _next.text,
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
    Haptics.success();
    AppSnack.show(context, 'Password updated', kind: SnackKind.success);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Change password', style: context.text.headlineSmall),
            const SizedBox(height: 20),
            AppTextField(
              label: 'Current password',
              controller: _current,
              obscure: true,
              validator: Validators.passwordRequired,
              textInputAction: TextInputAction.next,
              enabled: !_loading,
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: 'New password',
              hint: 'At least 8 characters',
              controller: _next,
              obscure: true,
              validator: Validators.newPassword,
              textInputAction: TextInputAction.next,
              enabled: !_loading,
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: 'Confirm new password',
              controller: _confirm,
              obscure: true,
              validator: Validators.matches(() => _next.text),
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _save(),
              enabled: !_loading,
            ),
            const SizedBox(height: 20),
            FormErrorBanner(message: _error),
            AppButton(
              label: 'Update password',
              loading: _loading,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}

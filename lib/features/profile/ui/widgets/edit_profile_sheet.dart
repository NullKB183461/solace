import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/core.dart';
import '../../../../data/data.dart';
import '../../../../shared/shared.dart';
import '../../../authentication/cubit/auth_cubit.dart';
import '../../../authentication/ui/widgets/auth_layout.dart';

class EditProfileSheet extends StatefulWidget {
  const EditProfileSheet({super.key, required this.user});

  final AppUser user;

  @override
  State<EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<EditProfileSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name = TextEditingController(
    text: widget.user.name,
  );
  late final TextEditingController _bio = TextEditingController(
    text: widget.user.bio,
  );
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _bio.dispose();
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
    final error = await context.read<AuthCubit>().updateProfile(
      name: _name.text.trim(),
      bio: _bio.text.trim(),
    );
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _loading = false;
        _error = error;
      });
      return;
    }
    Haptics.success();
    AppSnack.show(context, 'Profile updated', kind: SnackKind.success);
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
            Text('Edit profile', style: context.text.headlineSmall),
            const SizedBox(height: 20),
            AppTextField(
              label: 'Name',
              controller: _name,
              validator: Validators.name,
              textInputAction: TextInputAction.next,
              enabled: !_loading,
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: 'About you',
              hint: 'A line about you (optional)',
              controller: _bio,
              minLines: 2,
              maxLines: 3,
              enabled: !_loading,
            ),
            const SizedBox(height: 20),
            FormErrorBanner(message: _error),
            AppButton(
              label: 'Save changes',
              loading: _loading,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}

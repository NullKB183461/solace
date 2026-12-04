import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../nav_cubit.dart';

/// Back and focus rules for the tab shell:
///
/// * Android back (button or gesture) on Journal, Mood, Talk or You returns
///   to Home; on Home it leaves the app as usual. Screens, sheets and
///   dialogs opened on top handle back first, so they close in order.
/// * Changing tab drops keyboard focus left in the previous tab, so its
///   keyboard never stays up over the new tab (hiding the navigation bar).
class ShellNavigationScope extends StatelessWidget {
  const ShellNavigationScope({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return BlocListener<NavCubit, int>(
      listener: (_, _) => FocusManager.instance.primaryFocus?.unfocus(),
      child: BlocBuilder<NavCubit, int>(
        builder: (context, index) => PopScope(
          canPop: index == NavCubit.home,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) context.read<NavCubit>().goTo(NavCubit.home);
          },
          child: child,
        ),
      ),
    );
  }
}

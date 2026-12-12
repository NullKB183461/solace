import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solace/features/authentication/ui/register_screen.dart';
import 'package:solace/features/authentication/ui/sign_in_screen.dart';

import 'support/fakes.dart';

/// The auth screens animate continuously, so pump fixed time.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> pump(WidgetTester tester, Widget screen) async {
  tester.view.physicalSize = const Size(420, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(theme: testTheme(), home: screen));
  await settle(tester);
}

void main() {
  testWidgets('sign-in: a fixed field loses its message straight away', (
    tester,
  ) async {
    await pump(tester, const SignInScreen());
    // Before any attempt, nothing is flagged while typing.
    await tester.enterText(find.byType(TextFormField).first, 'a');
    await settle(tester);
    expect(find.text('Please enter your email'), findsNothing);
    await tester.enterText(find.byType(TextFormField).first, '');

    await tester.tap(find.text('Sign in'));
    await settle(tester);
    expect(find.text('Please enter your email'), findsOneWidget);
    expect(find.text('Please enter your password'), findsOneWidget);

    await tester.enterText(
      find.byType(TextFormField).first,
      'someone@example.com',
    );
    await settle(tester);
    expect(find.text('Please enter your email'), findsNothing);
    expect(
      find.text('Please enter your password'),
      findsOneWidget,
      reason: 'the untouched field keeps its message',
    );
  });

  testWidgets('sign-up: the same after a failed attempt', (tester) async {
    await pump(tester, const RegisterScreen());
    List<String?> errors() => [
      for (final d in tester.widgetList<InputDecorator>(
        find.byType(InputDecorator),
      ))
        d.decoration.errorText,
    ];
    await tester.ensureVisible(find.text('Create account'));
    await tester.tap(find.text('Create account'));
    await settle(tester);
    final before = errors();
    expect(before.first, 'Please tell us what to call you');
    expect(before[1], 'Please enter your email');

    await tester.enterText(find.byType(TextFormField).first, 'Mia');
    await settle(tester);
    final after = errors();
    expect(after.first, isNull, reason: 'the fixed name field is clear');
    expect(after.skip(1), before.skip(1), reason: 'the others are unchanged');
  });
}

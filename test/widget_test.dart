import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ejbl_bigasan/main.dart';
import 'package:ejbl_bigasan/features/auth/login_screen.dart';

void main() {
  testWidgets(
      'Login screen enforces Supabase auth and exposes zero demo shortcuts',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: EjblBigasanApp(),
      ),
    );
    await tester.pumpAndSettle();

    // 1. App starts locked on LoginScreen
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Sign in →'), findsOneWidget);
    expect(find.text('Authorized EJBL personnel only'), findsOneWidget);

    // 2. Demo access and offline role switching must NOT exist
    expect(find.text('Quick demo access'), findsNothing);
    expect(find.text('Opens account instantly'), findsNothing);
    expect(find.byType(MainShellScreen), findsNothing);

    // 3. Empty submit triggers email validation
    await tester.ensureVisible(find.text('Sign in →'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign in →'));
    await tester.pumpAndSettle();
    expect(find.text('Email address is required.'), findsOneWidget);

    // 4. Valid credentials without configured Supabase stay blocked on LoginScreen
    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(2));
    await tester.enterText(fields.at(0), 'admin@ejblbigasan.com');
    await tester.enterText(fields.at(1), 'SecurePass123!');
    await tester.tap(find.text('Sign in →'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Unable to connect to EJBL server (missing backend configuration). Contact the administrator.',
      ),
      findsOneWidget,
    );
    expect(find.byType(MainShellScreen), findsNothing);
  });
}

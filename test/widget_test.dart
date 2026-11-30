import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ejbl_bigasan/main.dart';
import 'package:ejbl_bigasan/features/auth/login_screen.dart';

void main() {
  testWidgets('Quick demo login enters app directly and header/log work',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: EjblBigasanApp(),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Verify app starts at LoginScreen
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Sign in →'), findsOneWidget);

    // 2. Tap Quick demo access ("Manager") -> directly enters MainShellScreen
    await tester.ensureVisible(find.text('Manager'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Manager'));
    await tester.pumpAndSettle();

    expect(find.byType(MainShellScreen), findsOneWidget);

    // 3. Header must show ONLY "EJBL BIGASAN" and NOT "Daily Log"
    expect(find.text('EJBL BIGASAN'), findsOneWidget);
    expect(find.text('Daily Log'), findsNothing);

    // 4. Add Expenses tab works
    await tester.ensureVisible(find.text('Add Expenses'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add Expenses'));
    await tester.pumpAndSettle();
    expect(find.text('Save expense'), findsOneWidget);

    // 5. Others payment option shows sub-options
    await tester.ensureVisible(find.text('Others'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Others'));
    await tester.pumpAndSettle();
    expect(find.text('Bank Transfer'), findsOneWidget);

    // 6. Switch back to Add Sales and check Consignment "Other" option
    await tester.ensureVisible(find.text('Add Sales'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add Sales'));
    await tester.pumpAndSettle();
    expect(find.text('Save sale'), findsOneWidget);

    // 7. 3-dots PopupMenuButton opens menu
    await tester.ensureVisible(find.byIcon(Icons.more_horiz_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.more_horiz_rounded));
    await tester.pumpAndSettle();
    expect(find.text('View all transactions'), findsWidgets);
  });
}

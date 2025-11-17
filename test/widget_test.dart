// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';

import 'package:nutriscan_app/main.dart';

void main() {
  testWidgets('NutriScan app smoke test', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const NutriScanApp());

    // Verify that our home screen loads with the app name and main button.
    expect(find.text('NutriScan'), findsOneWidget);
    expect(find.text('Start'), findsOneWidget);
    expect(find.text('Smart Recognition'), findsOneWidget);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const EmergencyApp());

    expect(find.text('Emergency App'), findsOneWidget);
    expect(find.byIcon(Icons.contacts), findsOneWidget);
  });
}

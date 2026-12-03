import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/main.dart';

void main() {
  testWidgets('SMARTROSTER AI app loads', (WidgetTester tester) async {
    await tester.pumpWidget(const SmartRosterApp());

    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
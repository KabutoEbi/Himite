import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:himite/screens/report_screen.dart';

void main() {
  testWidgets('report requires a reason before contacting the backend', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: ReportScreen(postId: 'post')),
    );
    await tester.tap(find.text('通報を送信'));
    await tester.pump();
    expect(find.text('理由を入力してください'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

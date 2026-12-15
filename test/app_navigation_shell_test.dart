import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:himite/widgets/app_navigation_shell.dart';

void main() {
  testWidgets(
    'settings descendants hide navigation until an explicit other section opens',
    (tester) async {
      final controller = AppNavigationController();
      await tester.pumpWidget(
        MaterialApp(
          home: AppNavigationShell(
            controller: controller,
            home: const Scaffold(body: Text('ホーム')),
            bottomBar: const BottomAppBar(child: Text('固定ボタン')),
          ),
        ),
      );
      unawaited(
        controller.open<void>(
          '/settings',
          (_) => const Scaffold(body: Text('設定')),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('固定ボタン'), findsNothing);
      unawaited(
        controller.key.currentState!.push<void>(
          MaterialPageRoute(
            builder: (_) => const Scaffold(body: Text('アカウント管理')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('固定ボタン'), findsNothing);
      unawaited(
        controller.open<void>(
          '/archive',
          (_) => const Scaffold(body: Text('アーカイブ')),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('固定ボタン'), findsOneWidget);
      controller.key.currentState!.pop();
      await tester.pumpAndSettle();
      expect(find.text('固定ボタン'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
    },
  );
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobsim_example/main.dart';

void main() {
  testWidgets('发送后切换聊天室，两个会话各自保留历史', (tester) async {
    await tester.pumpWidget(const ChatExample());
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '只发给顾问');
    await tester.tap(find.byTooltip('发送'));
    await tester.pumpAndSettle();
    expect(find.text('只发给顾问'), findsOneWidget);
    await tester.tap(find.text('聊天室'));
    await tester.pumpAndSettle();
    expect(find.text('欢迎加入项目组'), findsOneWidget);
    expect(find.text('只发给顾问'), findsNothing);
    await tester.tap(find.text('单聊'));
    await tester.pumpAndSettle();
    expect(find.text('只发给顾问'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

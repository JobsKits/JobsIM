import 'package:flutter_test/flutter_test.dart';
import 'package:jobs_mobile_db/jobs_mobile_db.dart';
import 'package:jobs_mobile_db_example/main.dart';
import 'package:material_ui/material_ui.dart';

// 作用：用 flutter test 验证按钮顺序，冷启动时禁止自动生成或清空消息。
void main() {
  testWidgets('seed, enqueue, reopen, acknowledge twice', (
    tester,
  ) async {
    final calls = <SampleAction>[];
    await tester.pumpWidget(
      OutboxExample(
        run: (action) async {
          calls.add(action);
          return {
            'engine': 'test',
            'count': switch (action) {
              SampleAction.status => 0,
              SampleAction.seed => 1000,
              _ => 1001,
            },
            'pending': {SampleAction.send, SampleAction.reopen}.contains(action)
                ? 1
                : 0,
            'sent': action == SampleAction.ack ? 1 : 0,
          };
        },
      ),
    );
    await tester.pumpAndSettle();
    for (final action in [
      SampleAction.seed,
      SampleAction.send,
      SampleAction.reopen,
      SampleAction.ack,
      SampleAction.ack,
    ]) {
      await tester.tap(find.byKey(ValueKey(action)));
      await tester.pumpAndSettle();
      expect(calls.last, action);
    }
    expect(calls.length, 6);
    expect(find.text('1001'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
  });

  test('reject unsupported pages before invoking the native bridge', () async {
    const database = JobsMobileDB();
    for (final page in [-1, 200]) {
      await expectLater(
        database.run(
          SampleAction.page,
          page: page,
        ),
        throwsRangeError,
      );
    }
  });

  testWidgets('retry only reads the existing queue', (tester) async {
    final calls = <SampleAction>[];
    await tester.pumpWidget(
      OutboxExample(
        run: (action) async {
          calls.add(action);
          if (calls.length == 1) throw StateError('read failed');
          return {
            'engine': 'test',
            'count': 1001,
            'pending': 1,
            'sent': 0,
          };
        },
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(calls, [SampleAction.status, SampleAction.status]);
    expect(find.byKey(const ValueKey(SampleAction.reopen)), findsOneWidget);
  });
}

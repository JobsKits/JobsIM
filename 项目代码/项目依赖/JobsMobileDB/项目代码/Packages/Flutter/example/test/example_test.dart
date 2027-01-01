import 'package:flutter_test/flutter_test.dart';
import 'package:jobs_mobile_db/jobs_mobile_db.dart';
import 'package:jobs_mobile_db_example/main.dart';

// 作用：用受控回调核对按钮顺序与只读重试。在 example 目录执行 flutter test。
void main() {
  testWidgets('启动只读，写入后先重开，再确认两次', (tester) async {
    final calls = <SampleAction>[];
    await tester.pumpWidget(
      ExampleApp(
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
    expect(calls, [SampleAction.status]);
    for (final label in ['生成 1,000 条样例', '离线发送一条', '重开数据库', '确认投递', '再次确认']) {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }
    expect(calls, [
      SampleAction.status,
      SampleAction.seed,
      SampleAction.send,
      SampleAction.reopen,
      SampleAction.ack,
      SampleAction.ack,
    ]);
    expect(find.text('消息 1001 · 待发 0 · 已发送 1'), findsOneWidget);
  });

  testWidgets('平台缺失时重试只读，恢复待发队列', (tester) async {
    final calls = <SampleAction>[];
    await tester.pumpWidget(
      ExampleApp(
        run: (action) async {
          calls.add(action);
          if (calls.length == 1) throw UnsupportedError('desktop');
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
    expect(find.textContaining('当前平台不支持'), findsOneWidget);
    await tester.tap(find.text('重新读取'));
    await tester.pumpAndSettle();
    expect(calls, [SampleAction.status, SampleAction.status]);
    expect(find.text('重开数据库'), findsOneWidget);
  });
}

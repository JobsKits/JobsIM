import 'package:flutter/services.dart' show MissingPluginException;
import 'package:jobs_mobile_db/jobs_mobile_db.dart';
import 'package:material_ui/material_ui.dart';

// 作用：演示离线消息重开与重复确认。在 example 目录执行 flutter run -t lib/main.dart。
void main() {
  runApp(const ExampleApp());
}

typedef RunAction = Future<Map<String, dynamic>> Function(SampleAction);

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key, this.run});

  final RunAction? run;

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData.light(),
    darkTheme: ThemeData.dark(),
    home: _Outbox(
      run: run ?? const JobsMobileDB().run,
    ),
  );
}

class _Outbox extends StatefulWidget {
  const _Outbox({required this.run});

  final RunAction run;

  @override
  State<_Outbox> createState() => _OutboxState();
}

class _OutboxState extends State<_Outbox> {
  Map<String, dynamic>? snapshot;
  SampleAction? last;
  String? error;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    // 启动时只读现有状态，不覆盖上次留下的待发消息。
    execute(SampleAction.status);
  }

  Future<void> execute(SampleAction action) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      snapshot = await widget.run(action);
      last = action;
    } on UnsupportedError {
      error = '当前平台不支持原生数据库。请在 iOS、Android 或支持 JSPI 和 OPFS 的浏览器运行。';
    } on MissingPluginException {
      error = '原生插件未加载，请完整构建并重新启动应用。';
    } catch (failure) {
      error = '数据库操作失败：$failure';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = snapshot;
    final (action, label) = switch (data) {
      {'count': 0} => (SampleAction.seed, '生成 1,000 条样例'),
      {'count': 1000} => (SampleAction.send, '离线发送一条'),
      {'pending': 1} when last != SampleAction.reopen => (
        SampleAction.reopen,
        '重开数据库',
      ),
      {'pending': 1} => (SampleAction.ack, '确认投递'),
      {'sent': 1} => (SampleAction.ack, '再次确认'),
      _ => (SampleAction.status, '重新读取'),
    };
    return Scaffold(
      appBar: AppBar(
        title: const Text('离线消息队列'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text('账号 A · 明文样例，仅在本机操作。离线发送后可以重启应用检查待发数。'),
            const SizedBox(height: 20),
            if (data != null) ...[
              Text(
                'SQLite ${data['engine']}',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              Text(
                '消息 ${data['count']} · 待发 ${data['pending']} · 已发送 ${data['sent']}',
              ),
              if (last == SampleAction.ack) const Text('投递已确认，重复确认不会新增消息。'),
            ],
            const SizedBox(height: 16),
            if (busy)
              const LinearProgressIndicator()
            else if (error != null) ...[
              Text(error!),
              OutlinedButton(
                onPressed: () => execute(SampleAction.status),
                child: const Text('重新读取'),
              ),
            ] else
              FilledButton(
                onPressed: () => execute(action),
                child: Text(label),
              ),
          ],
        ),
      ),
    );
  }
}

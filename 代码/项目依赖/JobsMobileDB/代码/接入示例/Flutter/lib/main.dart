// dart format off
import 'package:jobs_mobile_db/jobs_mobile_db.dart';
import 'package:material_ui/material_ui.dart';
import 'strings.dart';
// dart format on

// 作用：在本目录执行 flutter run，体验离线写入、重开和重复确认。
void main() {
  const database = JobsMobileDB();
  runApp(
    OutboxExample(
      run: database.run,
    ),
  );
}

class OutboxExample extends StatelessWidget {
  const OutboxExample({
    super.key,
    required this.run,
  });

  final DatabaseOperation run;

  @override
  Widget build(BuildContext context) {
    ThemeData palette(Brightness brightness) {
      return ThemeData(
        brightness: brightness,
        colorSchemeSeed: const Color(0xff146457),
      );
    }

    return MaterialApp(
      title: 'JobsMobileDB',
      debugShowCheckedModeBanner: false,
      theme: palette(Brightness.light),
      darkTheme: palette(Brightness.dark),
      home: _Outbox(
        run: run,
      ),
    );
  }
}

typedef DatabaseOperation = Future<Map<String, dynamic>> Function(SampleAction);

class _Outbox extends StatefulWidget {
  const _Outbox({
    required this.run,
  });

  final DatabaseOperation run;

  @override
  State<_Outbox> createState() => _OutboxState();
}

class _OutboxState extends State<_Outbox> {
  Map<String, dynamic>? _snapshot;
  SampleAction? _last;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // 每次启动只读当前状态，保留上次强退时写入的待发消息。
    _execute(SampleAction.status);
  }

  Future<void> _execute(SampleAction action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await widget.run(action);
      if (!mounted) return;
      _snapshot = result;
      _last = action;
    } catch (error) {
      _error = error.toString();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final data = _snapshot;
    final tr = labelsFor(View.of(context).platformDispatcher.locales);
    final pending = data?['pending'] == 1;
    final count = data?['count'] as int? ?? 0;
    final action = count == 0
        ? SampleAction.seed
        : count == 1000
        ? SampleAction.send
        : pending && _last != SampleAction.reopen
        ? SampleAction.reopen
        : SampleAction.ack;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 420,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'JobsMobileDB',
                    style: theme.textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(tr('demo')),
                  const SizedBox(height: 24),
                  if (_busy) const LinearProgressIndicator(),
                  if (data != null) ...[
                    Card.filled(
                      child: Padding(
                        padding: const EdgeInsets.all(22),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'SQLite ${data['engine']}',
                              style: theme.textTheme.titleMedium,
                            ),
                            const Divider(height: 28),
                            for (final metric in ['count', 'pending', 'sent'])
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 5,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(child: Text(tr(metric))),
                                    Text(
                                      '${data[metric]}',
                                      style: theme.textTheme.headlineSmall,
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        '${tr(_last == SampleAction.status ? 'page' : _last!.name)} · ${tr('verified')}',
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  if (_error != null) ...[
                    SelectableText(
                      _error!,
                      style: TextStyle(
                        color: theme.colorScheme.error,
                      ),
                    ),
                    FilledButton(
                      onPressed: _busy
                          ? null
                          : () => _execute(SampleAction.status),
                      child: Text(tr('retry')),
                    ),
                  ] else if (data != null)
                    FilledButton(
                      key: ValueKey(action),
                      onPressed: _busy ? null : () => _execute(action),
                      child: Text(tr(action.name)),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

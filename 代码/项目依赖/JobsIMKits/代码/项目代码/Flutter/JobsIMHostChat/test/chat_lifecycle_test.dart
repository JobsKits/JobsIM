import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobsim_host_chat/jobsim_direct_chat.dart';

void main() {
  testWidgets('new page waits for navigation and ignores stale failures',
      (tester) async {
    final controller = JobsIMHostController();
    final navigation = Completer<void>();
    final errors = <Object>[];
    var opens = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: JobsIMHostChat(
            controller: controller,
            contactLabel: 'open',
            resolveTarget: () async => direct('A', Transport()),
            openingMode: JobsIMOpeningMode.newPage,
            onNavigate: (_) {
              opens++;
              return navigation.future;
            },
            onError: errors.add,
            child: const SizedBox(),
          ),
        ),
      ),
    );
    final button = find.byKey(const ValueKey('jobsim-contact-launcher'));
    await tester.tap(button);
    await tester.pump();
    expect(tester.widget<FloatingActionButton>(button).onPressed, isNull);
    expect(opens, 1);
    controller.close();
    await tester.pump();
    expect(tester.widget<FloatingActionButton>(button).onPressed, isNotNull);
    navigation.completeError(Exception('stale navigation'));
    await tester.pump();
    expect(errors, isEmpty);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });

  testWidgets('retry retains original id and text', (tester) async {
    final t = Transport();
    await start(tester, t);
    t.result.completeError(Exception('lost receipt'));
    await tester.pump();
    t.result = Completer<String>();
    await tester.tap(find.text('retry'));
    await tester.pump();
    expect(t.sent.length, 2);
    expect(t.sent.first, t.sent.last);
    t.result.complete('s1');
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('close while resolving should not reopen the closed target',
      (tester) async {
    final t = Transport();
    final controller = JobsIMHostController();
    final resolver = Completer<JobsIMChatTarget?>();
    await openLauncher(tester, controller, resolver);
    controller.close();
    resolver.complete(direct('old target', t));
    await tester.pump();
    await tester.pump();
    final label = controller.target?.label;
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
    expect(label, isNull);
    expect(t.reads, 0);
  });

  testWidgets(
      'history confirmation unlocks next send before pending transport resolves',
      (tester) async {
    final t = Transport();
    await start(tester, t);
    t.history = [
      JobsIMMessage(
        id: 's1',
        clientId: t.sent.first.$1,
        own: true,
        text: 'first',
        hasImage: false,
      ),
    ];
    await tester.tap(find.byTooltip('refresh'));
    await tester.pump();
    await tester.pump();
    expect(t.reads, 2);
    expect(find.byType(SelectableText), findsOneWidget);
    final firstSend = t.result;
    t.result = Completer<String>();
    await tester.enterText(find.byType(TextField), 'second');
    await tester.tap(find.byKey(send));
    await tester.pump();
    expect(t.sent.length, 2);
    firstSend.completeError(Exception('late'));
    await tester.pump();
    expect(find.text('retry'), findsNothing);
    expect(tester.widget<IconButton>(find.byKey(send)).onPressed, isNull);
    t.result.complete('s2');
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('an open target should not be replaced by a late launcher result',
      (tester) async {
    final old = Transport();
    final current = Transport();
    final controller = JobsIMHostController();
    final resolver = Completer<JobsIMChatTarget?>();
    await openLauncher(tester, controller, resolver);
    await controller.open(direct('B', current));
    await tester.pump();
    await tester.pump();
    expect(controller.target?.label, 'B');
    resolver.complete(direct('A', old));
    await tester.pump();
    await tester.pump();
    final label = controller.target?.label;
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
    expect(label, 'B');
    expect(old.reads, 0);
    expect(current.reads, 1);
  });

  testWidgets(
      'controller replacement ignores an old resolver during a new open',
      (tester) async {
    final previous = JobsIMHostController();
    final next = JobsIMHostController();
    final stale = Completer<JobsIMChatTarget?>();
    final latest = Completer<JobsIMChatTarget?>();
    final first = Transport();
    await openLauncher(tester, previous, stale);
    await openLauncher(tester, next, latest);
    stale.complete(direct('old', first));
    await tester.pump();
    expect(next.target, isNull);
    expect(first.reads, 0);
    latest.complete(direct('new', Transport()));
    await tester.pump();
    expect(next.target?.label, 'new');
    await tester.pumpWidget(const SizedBox());
    previous.dispose();
    next.dispose();
  });

  testWidgets('same controller can launch again before stale resolution',
      (tester) async {
    final controller = JobsIMHostController();
    final stale = Completer<JobsIMChatTarget?>();
    final latest = Completer<JobsIMChatTarget?>();
    final first = Transport();
    await openLauncher(tester, controller, stale);
    controller.close();
    await openLauncher(tester, controller, latest);
    stale.complete(direct('old', first));
    await tester.pump();
    expect(controller.target, isNull);
    expect(first.reads, 0);
    latest.complete(direct('new', Transport()));
    await tester.pump();
    expect(controller.target?.label, 'new');
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });
}

Future<void> openLauncher(
  WidgetTester tester,
  JobsIMHostController controller,
  Completer<JobsIMChatTarget?> resolver,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: JobsIMHostChat(
          controller: controller,
          contactLabel: 'open',
          resolveTarget: () => resolver.future,
          child: const SizedBox(),
        ),
      ),
    ),
  );
  await tester.tap(find.byKey(const ValueKey('jobsim-contact-launcher')));
  await tester.pump();
}

class Transport implements JobsIMTransport {
  List<JobsIMMessage> history = [];
  final sent = <(String, String)>[];
  var result = Completer<String>();
  int reads = 0;
  @override
  Future<List<JobsIMMessage>> messages() async {
    reads++;
    return history;
  }

  @override
  Future<String> sendText(String id, String text) {
    sent.add((id, text));
    return result.future;
  }

  @override
  Future<Uint8List> loadImage(String id) => throw UnimplementedError();
  @override
  Future<String> sendImage(String id, JobsIMImage image) =>
      throw UnimplementedError();
}

JobsIMChatTarget direct(String label, Transport t) => JobsIMChatTarget(
      label: label,
      transport: t,
      text: (key) => key,
      pickImage: () async => null,
    );

const send = ValueKey('jobsim-chat-send');
Widget panel(Transport t) => MaterialApp(
      home: Scaffold(
        body: JobsIMDirectChatPanel(target: direct('title', t)),
      ),
    );

Future<void> start(WidgetTester tester, Transport t) async {
  await tester.pumpWidget(panel(t));
  await tester.pump();
  await tester.enterText(find.byType(TextField), 'first');
  await tester.tap(find.byKey(send));
  await tester.pump();
  expect(t.sent.single.$2, 'first');
}

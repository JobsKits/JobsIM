import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobsim_host_chat/jobsim_host_chat.dart';

import 'chat_lifecycle_test.dart' show Transport, send;

final _pixel = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
);

JobsIMMessage _message(String id, {bool image = false}) =>
    JobsIMMessage(id: id, own: false, text: 'history-$id', hasImage: image);

class _History extends Transport {
  final images = <String, Completer<Uint8List>>{};
  final requests = <String>[];
  Completer<List<JobsIMMessage>>? waiting;
  bool failImage = false;

  @override
  Future<List<JobsIMMessage>> messages() => waiting?.future ?? super.messages();

  @override
  Future<Uint8List> loadImage(String id) {
    requests.add(id);
    if (failImage) throw StateError('offline');
    return images[id]?.future ?? Future.value(_pixel);
  }
}

JobsIMChatTarget _target(_History transport, {bool room = false}) {
  final factory = room ? JobsIMChatTarget.room : JobsIMChatTarget.new;
  return factory(
    label: room ? 'group' : 'direct',
    transport: transport,
    text: (key) => key,
    pickImage: () async => null,
  );
}

Widget _panel(JobsIMChatTarget target) => MaterialApp(
  home: Scaffold(body: JobsIMChatPanel(target: target)),
);

Future<void> _refresh(WidgetTester tester) async {
  await tester.tap(find.byTooltip('refresh'));
  await tester.pump();
  await tester.pump();
}

void main() {
  testWidgets('image cache evicts older previews while keeping nearby rows', (
    tester,
  ) async {
    final transport = _History()
      ..history = [for (var i = 0; i < 80; i++) _message('m$i', image: true)];
    await tester.pumpWidget(_panel(_target(transport)));
    await tester.pumpAndSettle();
    final list = tester.state<ScrollableState>(
      find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    final first = transport.requests.first;
    await _refresh(tester);
    expect(transport.requests.where((id) => id == first), hasLength(1));
    for (var page = 1; page <= 12; page++) {
      list.position.jumpTo(550.0 * page);
      await tester.pumpAndSettle();
    }
    expect(transport.requests.toSet().length, greaterThan(24));
    list.position.jumpTo(0);
    await tester.pumpAndSettle();
    expect(transport.requests.where((id) => id == first), hasLength(2));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'synchronous image failures can retry without breaking the list',
    (tester) async {
      final transport = _History()
        ..history = [_message('photo', image: true)]
        ..failImage = true;
      await tester.pumpWidget(_panel(_target(transport)));
      await tester.pumpAndSettle();
      expect(find.text('retryImage'), findsOneWidget);
      transport.failImage = false;
      await tester.tap(find.text('retryImage'));
      await tester.pumpAndSettle();
      expect(transport.requests, ['photo', 'photo']);
      expect(find.byType(Image), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('rejects blank receipts and retries with the original id', (
    tester,
  ) async {
    final transport = _History();
    await tester.pumpWidget(_panel(_target(transport)));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'original draft');
    await tester.tap(find.byKey(send));
    transport.result.complete('  ');
    await tester.pump();
    expect(find.text('retry'), findsOneWidget);
    transport.result = Completer<String>();
    await tester.tap(find.text('retry'));
    expect(transport.sent.last, transport.sent.first);
    expect(transport.sent.length, 2);
    transport.result.complete('ok');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('long history is lazy and drops duplicate or missing ids', (
    tester,
  ) async {
    final transport = _History()
      ..history = [
        for (var i = 0; i < 5000; i++) _message('m$i'),
        _message('m4999'),
        _message(''),
      ];
    await tester.pumpWidget(_panel(_target(transport)));
    await tester.pump();
    expect(find.text('history-m4999'), findsOneWidget);
    expect(find.text('history-'), findsNothing);
    expect(find.byType(SelectableText).evaluate().length, lessThan(50));
    expect(find.text('history-m0'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('same list position does not expose the previous image', (
    tester,
  ) async {
    final transport = _History()..history = [_message('one', image: true)];
    await tester.pumpWidget(_panel(_target(transport)));
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsOneWidget);
    transport.history = [_message('two', image: true)];
    transport.images['two'] = Completer<Uint8List>();
    await _refresh(tester);
    expect(find.byType(Image), findsNothing);
    transport.images['two']!.complete(_pixel);
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('closing or switching a conversation removes only its preview', (
    tester,
  ) async {
    final transport = _History()..history = [_message('one', image: true)];
    await tester.pumpWidget(_panel(_target(transport)));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Image));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsOneWidget);
    await tester.pumpWidget(_panel(_target(_History())));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    expect(find.text('empty'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('reused transport cannot mix a direct chat and a room', (
    tester,
  ) async {
    final transport = _History()..history = [_message('private')];
    await tester.pumpWidget(_panel(_target(transport)));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'private draft');
    transport.history = [_message('public')];
    await tester.pumpWidget(_panel(_target(transport, room: true)));
    await tester.pump();
    expect(find.text('private draft'), findsNothing);
    expect(find.text('history-private'), findsNothing);
    expect(find.text('history-public'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('24 reversed stale reads stay isolated and polling stops', (
    tester,
  ) async {
    final reads = <Completer<List<JobsIMMessage>>>[];
    for (var index = 0; index < 24; index++) {
      final read = Completer<List<JobsIMMessage>>();
      reads.add(read);
      final transport = _History()..waiting = read;
      await tester.pumpWidget(_panel(_target(transport, room: index.isOdd)));
    }
    final current = _History()..history = [_message('current')];
    await tester.pumpWidget(_panel(_target(current)));
    for (final old in reads.reversed) {
      old.complete([_message('stale')]);
    }
    await tester.pump();
    expect(find.text('history-current'), findsOneWidget);
    expect(find.text('history-stale'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 1));
    expect(current.reads, 1);
    expect(tester.takeException(), isNull);
  });
}

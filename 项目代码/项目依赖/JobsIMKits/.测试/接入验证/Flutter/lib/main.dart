import 'dart:ui' as ui;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:jobsim_host_chat/jobsim_direct_chat.dart';
import 'package:jobsim_host_chat/jobsim_chat_room.dart';

void main() => runApp(const ChatExample());

class LocalChat implements JobsIMTransport {
  LocalChat(this.greeting);
  final String greeting;
  final sent = <String, JobsIMMessage>{};
  final images = <String, Uint8List>{};

  @override
  Future<List<JobsIMMessage>> messages() async => [
    JobsIMMessage(
      id: 'hello',
      own: false,
      senderName: '小林',
      text: greeting,
      hasImage: false,
    ),
    ...sent.values,
  ];

  @override
  Future<String> sendText(String clientId, String text) async => sent
      .putIfAbsent(
        clientId,
        () => JobsIMMessage(
          id: 'local-$clientId',
          clientId: clientId,
          own: true,
          text: text,
          hasImage: false,
        ),
      )
      .id;

  @override
  Future<String> sendImage(String clientId, JobsIMImage image) async {
    final message = sent.putIfAbsent(
      clientId,
      () => JobsIMMessage(
        id: 'local-$clientId',
        clientId: clientId,
        own: true,
        text: image.caption,
        hasImage: true,
      ),
    );
    images.putIfAbsent(message.id, () => image.bytes);
    return message.id;
  }

  @override
  Future<Uint8List> loadImage(String messageId) async => images[messageId]!;
}

String label(String key) =>
    const {
      'send': '发送',
      'refresh': '刷新',
      'message': '输入消息',
      'close': '关闭',
      'retry': '重试',
      'attach': '附加示例图片',
      'loading': '正在加载',
      'empty': '暂无消息',
      'selectImage': '选择',
      'retryImage': '重试图片',
    }[key] ??
    key;

Future<JobsIMImage?> sample() async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawColor(Colors.teal, BlendMode.src);
  canvas.drawCircle(const Offset(48, 48), 24, Paint()..color = Colors.white);
  final picture = recorder.endRecording();
  final image = await picture.toImage(96, 96);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  picture.dispose();
  image.dispose();
  if (data == null) return null;
  return JobsIMImage(
    bytes: data.buffer.asUint8List(),
    filename: 'sample.png',
    contentType: 'image/png',
  );
}

class ChatExample extends StatefulWidget {
  const ChatExample({super.key});
  @override
  State<ChatExample> createState() => _ChatExampleState();
}

class _ChatExampleState extends State<ChatExample> {
  final direct = JobsIMChatTarget(
    label: '顾问',
    transport: LocalChat('你好，有什么可以帮你？'),
    pickImage: sample,
    text: label,
  );
  final room = JobsIMChatTarget.room(
    label: '项目组',
    transport: LocalChat('欢迎加入项目组'),
    pickImage: sample,
    text: label,
  );
  bool group = false;

  @override
  Widget build(BuildContext context) => MaterialApp(
    theme: ThemeData(colorSchemeSeed: Colors.teal),
    darkTheme: ThemeData(
      colorSchemeSeed: Colors.teal,
      brightness: Brightness.dark,
    ),
    home: Scaffold(
      appBar: AppBar(
        title: SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('单聊')),
            ButtonSegment(value: true, label: Text('聊天室')),
          ],
          selected: {group},
          onSelectionChanged: (v) => setState(() => group = v.single),
        ),
      ),
      body: SafeArea(
        child: group
            ? JobsIMChatRoom(target: room)
            : JobsIMDirectChatPanel(target: direct),
      ),
    ),
  );
}

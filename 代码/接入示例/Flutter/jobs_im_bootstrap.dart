import 'dart:convert';
import 'dart:io';

/// Flutter 移动和桌面宿主在登录前调用。浏览器使用 Web 示例。
Future<String> jobsIMServerName(Uri origin, String expectedID) async {
  final local = origin.scheme == 'http' && origin.host == '127.0.0.1';
  if ((!local && origin.scheme != 'https') ||
      origin.host.isEmpty ||
      origin.userInfo.isNotEmpty ||
      expectedID.trim().isEmpty) {
    throw ArgumentError('请提供 HTTPS 源地址和部署标识');
  }
  final client = HttpClient();
  try {
    return await _readName(
      client,
      origin.resolve('/api/bootstrap'),
      expectedID,
    ).timeout(const Duration(seconds: 8));
  } finally {
    client.close(force: true);
  }
}

Future<String> _readName(
  HttpClient client,
  Uri endpoint,
  String expectedID,
) async {
  final request = await client.getUrl(endpoint);
  request.followRedirects = false;
  final response = await request.close();
  if (response.statusCode != 200) {
    throw HttpException('JobsIM HTTP ${response.statusCode}');
  }
  final bytes = <int>[];
  await for (final data in response) {
    if (bytes.length + data.length > 1024 * 1024) {
      throw const FormatException('启动响应超过 1 MiB');
    }
    bytes.addAll(data);
  }
  final info = jsonDecode(utf8.decode(bytes));
  if (info is! Map<String, dynamic> ||
      info['protocolVersion'] != '1' ||
      info['deploymentId'] != expectedID ||
      info['name'] is! String ||
      (info['name'] as String).trim().isEmpty) {
    throw const FormatException('协议版本、部署标识或名称无效');
  }
  return info['name'] as String;
}

Future<void> main(List<String> args) async {
  if (args.length != 2) {
    stderr.writeln('用法：dart Flutter/jobs_im_bootstrap.dart 服务地址 部署标识');
    exitCode = 2;
    return;
  }
  try {
    stdout.writeln(await jobsIMServerName(Uri.parse(args[0]), args[1]));
  } catch (error) {
    stderr.writeln(error);
    exitCode = 1;
  }
}

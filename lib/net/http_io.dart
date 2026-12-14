// ============================================================
// http_io.dart — 极小的 HTTP 客户端壳（dart:io，无第三方依赖）
//
// 为什么自己写而不引 `package:http`：
//   · 我们要的能力只有三样：发一个带 JSON 的请求、读完整响应体、按需取消；
//   · 取消（[closeClient] / 传入的 client 被 close）在 AI 生成那种「用户随时
//     想中断」的场景里是必需项，裸 HttpClient 支持得最直接；
//   · 少一个依赖就少一处与 Flutter 版本的耦合。
//
// ⚠️ 本文件**不做任何语义翻译**：状态码、错误文本原样返回，由调用方决定
//    「401 是 Key 无效」还是「404 是路径不对」。翻译逻辑在
//    `domain/ai_probe.dart`（纯函数，可单测）。
// ============================================================

import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// 一次请求的结果。`error != null` 表示根本没拿到 HTTP 响应（网络层失败）。
class HttpResult {
  const HttpResult({required this.status, required this.body, this.error});

  const HttpResult.fail(String message)
    : status = 0,
      body = '',
      error = message;

  final int status;
  final String body;
  final String? error;

  bool get ok => error == null && status >= 200 && status < 300;
}

/// 判一个错误文本是否属于 TLS 握手失败（自签证书 / 证书不匹配等）。
///
/// 2.51.44：用户把公网服务地址换成裸 IP 的 `http://203.0.113.10/...` 后，
/// 设置里还留着旧的 `https://` 前缀，客户端拿到的是
/// `HandshakeException ... CERTIFICATE_VERIFY_FAILED`。裸 IP 的公网服务
/// 八成就是 http：命中握手失败时同址换 http 再试一次（不预先降级 https）。
bool isTlsHandshakeErrorText(String error) =>
    error.contains('HandshakeException') ||
    error.contains('CERTIFICATE_VERIFY_FAILED') ||
    error.contains('SSL handshake failed');

/// https → http 的同址回退地址；非 https 返回 null。
String? httpFallbackUrl(String url) =>
    url.toLowerCase().startsWith('https://')
        ? 'http://${url.substring(8)}'
        : null;

/// 发一次请求。
///
/// [client] 由调用方持有（要取消就 close 它）；不传则内部临时建一个并在结束时关闭。
Future<HttpResult> httpRequest(
  String url,
  String method,
  Map<String, String> headers,
  String body, {
  required Duration timeout,
  HttpClient? client,
}) async {
  final HttpResult first = await _httpRequestOnce(
    url,
    method,
    headers,
    body,
    timeout: timeout,
    client: client,
  );
  if (first.error != null && isTlsHandshakeErrorText(first.error!)) {
    final String? alt = httpFallbackUrl(url);
    if (alt != null) {
      final HttpResult second = await _httpRequestOnce(
        alt,
        method,
        headers,
        body,
        timeout: timeout,
        client: client,
      );
      if (second.error == null) return second;
      return HttpResult.fail(
        '${first.error}；改用 $alt 重试仍失败：${second.error}',
      );
    }
  }
  return first;
}

Future<HttpResult> _httpRequestOnce(
  String url,
  String method,
  Map<String, String> headers,
  String body, {
  required Duration timeout,
  HttpClient? client,
}) async {
  final own = client == null;
  final c = client ?? HttpClient();
  c.connectionTimeout = timeout;
  try {
    final req = await c
        .openUrl(method.toUpperCase(), Uri.parse(url))
        .timeout(timeout);
    headers.forEach((k, v) => req.headers.set(k, v));
    if (body.isNotEmpty) {
      final bytes = utf8.encode(body);
      req.headers.contentLength = bytes.length;
      req.add(bytes);
    }
    final res = await req.close().timeout(timeout);
    final text = await res.transform(utf8.decoder).join().timeout(timeout);
    return HttpResult(status: res.statusCode, body: text);
  } on TimeoutException {
    return HttpResult.fail('TimeoutException: 连接超时（${timeout.inSeconds} 秒）');
  } on SocketException catch (e) {
    return HttpResult.fail(e.message.isEmpty ? '$e' : e.message);
  } on HandshakeException catch (e) {
    return HttpResult.fail('SSL handshake failed: ${e.message}');
  } catch (e) {
    return HttpResult.fail('$e');
  } finally {
    if (own) c.close(force: true);
  }
}

/// JSON 解析失败返回 null（不抛）
Object? decodeJsonOrNull(String body) {
  try {
    return jsonDecode(body);
  } catch (_) {
    return null;
  }
}

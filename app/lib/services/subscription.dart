import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'parsers.dart';

/// Downloads a subscription address and turns it into servers.
/// Understands a plain or base64 list of links and the JSON list of Xray configs that v2rayN-style panels send.
Future<List<Parsed>> fetchSubscription(String url) async {
  final c = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    final req = await c.getUrl(Uri.parse(url));
    req.headers.set('user-agent', 'sing-box');
    final res = await req.close().timeout(const Duration(seconds: 30));
    if (res.statusCode != 200) throw ParseError('سرور اشتراک جواب ${res.statusCode} داد');
    return parseSubscription(await res.transform(utf8.decoder).join());
  } on SocketException {
    throw ParseError('به آدرس اشتراک وصل نشد؛ اینترنت یا آدرس را بررسی کن');
  } on TimeoutException {
    throw ParseError('سرور اشتراک جواب نداد؛ دوباره امتحان کن');
  } finally {
    c.close();
  }
}

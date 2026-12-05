import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../models/profile.dart';
import 'parsers.dart';
import 'softether.dart';

/// Outline "dynamic access key" (ssconf://). The address returns the real key:
/// either an ss:// link or a JSON like {"server": "...", "server_port": 1234, "password": "...", "method": "..."}.
/// Last good answers are kept in memory so a short network failure does not block reconnecting.
final Map<String, Map<String, dynamic>> _cache = {};

Future<Map<String, dynamic>> fetchDynamicKey(String url) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
  try {
    final req = await client.getUrl(Uri.parse(url)).timeout(const Duration(seconds: 15));
    final res = await req.close().timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) {
      throw ParseError('سرور کلید پویا جواب خطا داد (کد ${res.statusCode}). ممکن است لینک منقضی یا حذف شده باشد');
    }
    final body = (await res.transform(utf8.decoder).join().timeout(const Duration(seconds: 15))).trim();
    final data = _parseBody(body);
    _cache[url] = data;
    return data;
  } on ParseError {
    rethrow;
  } on TimeoutException {
    throw ParseError('دریافت کلید پویا زمان‌بر شد. اینترنت یا دسترسی به آدرس کلید را بررسی کن');
  } on SocketException {
    throw ParseError('به آدرس کلید پویا وصل نشدم. اینترنت را بررسی کن (این آدرس باید بدون VPN باز شود)');
  } on HandshakeException {
    throw ParseError('اتصال امن به آدرس کلید پویا برقرار نشد');
  } finally {
    client.close(force: true);
  }
}

Map<String, dynamic> _parseBody(String body) {
  if (body.startsWith('ss://')) return Map<String, dynamic>.from(parseLink(body).data);
  Object? j;
  try {
    j = jsonDecode(body);
  } catch (_) {
    throw ParseError('جواب آدرس کلید پویا قابل خواندن نیست (نه لینک ss:// و نه JSON)');
  }
  if (j is Map) {
    final host = j['server'] ?? j['host'];
    final port = j['server_port'] ?? j['port'];
    final method = j['method'] ?? j['cipher'];
    final password = j['password'];
    if (host != null && port != null && method != null && password != null) {
      return {
        'type': 'shadowsocks',
        'host': '$host',
        'port': port is int ? port : int.parse('$port'),
        'method': '$method',
        'password': '$password',
      };
    }
  }
  throw ParseError('قالب جواب کلید پویا پشتیبانی نمی‌شود');
}

/// Gives back a profile that has everything the engine needs. A normal profile is returned as is.
Future<Profile> resolveProfile(Profile p) async {
  if (p.proto == Proto.softether && p.data['ovpn'] == null) return softEtherToOpenVpn(p);
  final url = p.data['dynamic'] as String?;
  if (url == null) return p;
  Map<String, dynamic> real;
  try {
    real = await fetchDynamicKey(url);
  } on ParseError {
    final old = _cache[url];
    if (old == null) rethrow;
    real = old;
  }
  return Profile(
    id: p.id,
    name: p.name,
    proto: p.proto,
    data: {...p.data, ...real}..remove('dynamic'),
    createdAt: p.createdAt,
    pingMs: p.pingMs,
  );
}

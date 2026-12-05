import 'dart:convert';

import '../models/profile.dart';

class ParseError implements Exception {
  ParseError(this.message);
  final String message;
  @override
  String toString() => message;
}

/// What a pasted link or file turned into.
class Parsed {
  Parsed(this.proto, this.name, this.data);
  final Proto proto;
  final String name;
  final Map<String, dynamic> data;
}

String _b64(String s) {
  var t = s.trim().replaceAll('-', '+').replaceAll('_', '/');
  while (t.length % 4 != 0) {
    t += '=';
  }
  return utf8.decode(base64.decode(t));
}

Map<String, String> _q(Uri u) => {for (final e in u.queryParameters.entries) e.key: e.value};

/// Reads one share link: ss:// (Outline / Shadowsocks), vless://, vmess://, trojan://, hy2:// and ssconf:// (Outline dynamic key).
Parsed parseLink(String raw) {
  final text = raw.trim();
  if (text.isEmpty) throw ParseError('لینک خالی است');
  final scheme = text.contains('://') ? text.substring(0, text.indexOf('://')).toLowerCase() : '';
  switch (scheme) {
    case 'ss':
      return _ss(text);
    case 'ssconf':
      // Outline "dynamic access key": the app downloads the real ss:// key from this address. Kept as is.
      final u = Uri.parse(text.replaceFirst('ssconf://', 'https://'));
      return Parsed(Proto.outline, Uri.decodeComponent(u.fragment).isEmpty ? u.host : Uri.decodeComponent(u.fragment), {
        'dynamic': 'https://${u.host}${u.hasPort ? ':${u.port}' : ''}${u.path}${u.hasQuery ? '?${u.query}' : ''}',
        'host': u.host,
      });
    case 'vless':
    case 'trojan':
      return _uriStyle(text, scheme);
    case 'vmess':
      return _vmess(text);
    case 'hy2':
    case 'hysteria2':
      return _uriStyle(text, 'hysteria2');
    default:
      throw ParseError('این لینک شناخته نشد. باید با ss:// یا vless:// یا vmess:// یا trojan:// شروع شود');
  }
}

Parsed _ss(String text) {
  // ss://BASE64(method:password)@host:port/?plugin=...#name   or   ss://BASE64(method:password@host:port)#name
  final hashAt = text.indexOf('#');
  final name = hashAt >= 0 ? Uri.decodeComponent(text.substring(hashAt + 1)) : '';
  var body = hashAt >= 0 ? text.substring(0, hashAt) : text;
  body = body.substring('ss://'.length);
  String? plugin;
  final qAt = body.indexOf('?');
  if (qAt >= 0) {
    final qs = Uri.splitQueryString(body.substring(qAt + 1));
    plugin = qs['plugin'];
    body = body.substring(0, qAt);
  }
  body = body.replaceAll(RegExp(r'/$'), '');
  String method, password, host;
  int port;
  try {
    if (body.contains('@')) {
      final at = body.lastIndexOf('@');
      var userinfo = body.substring(0, at);
      final hostport = body.substring(at + 1);
      if (!userinfo.contains(':')) userinfo = _b64(Uri.decodeComponent(userinfo));
      final c = userinfo.indexOf(':');
      method = userinfo.substring(0, c);
      password = Uri.decodeComponent(userinfo.substring(c + 1));
      final hp = _hostPort(hostport);
      host = hp.$1;
      port = hp.$2;
    } else {
      final dec = _b64(body);
      final at = dec.lastIndexOf('@');
      final c = dec.indexOf(':');
      method = dec.substring(0, c);
      password = dec.substring(c + 1, at);
      final hp = _hostPort(dec.substring(at + 1));
      host = hp.$1;
      port = hp.$2;
    }
  } on ParseError {
    rethrow;
  } catch (_) {
    throw ParseError('لینک ss:// خراب است');
  }
  return Parsed(Proto.outline, name.isEmpty ? host : name, {
    'type': 'shadowsocks',
    'host': host,
    'port': port,
    'method': method,
    'password': password,
    if (plugin != null) 'plugin': plugin,
  });
}

(String, int) _hostPort(String s) {
  final m = RegExp(r'^\[?([^\]]+?)\]?:(\d{1,5})$').firstMatch(s.trim());
  if (m == null) throw ParseError('آدرس سرور یا پورت درست نیست');
  final port = int.parse(m.group(2)!);
  if (port < 1 || port > 65535) throw ParseError('پورت باید بین ۱ و ۶۵۵۳۵ باشد');
  return (m.group(1)!, port);
}

Parsed _uriStyle(String text, String type) {
  final Uri u;
  try {
    u = Uri.parse(text);
  } catch (_) {
    throw ParseError('لینک $type خراب است');
  }
  if (u.host.isEmpty || !u.hasPort && type != 'hysteria2') throw ParseError('در لینک آدرس یا پورت سرور نیست');
  final secret = Uri.decodeComponent(u.userInfo);
  if (secret.isEmpty) throw ParseError(type == 'trojan' ? 'در لینک رمز نیست' : 'در لینک شناسه (UUID) نیست');
  final q = _q(u);
  return Parsed(Proto.v2ray, Uri.decodeComponent(u.fragment).isEmpty ? u.host : Uri.decodeComponent(u.fragment), {
    'type': type,
    'host': u.host,
    'port': u.hasPort ? u.port : 443,
    if (type == 'trojan' || type == 'hysteria2') 'password': secret else 'uuid': secret,
    'network': q['type'] ?? 'tcp',
    'security': q['security'] ?? (type == 'trojan' ? 'tls' : 'none'),
    if (q['sni'] != null) 'sni': q['sni'],
    if (q['host'] != null) 'wsHost': q['host'],
    if (q['path'] != null) 'path': q['path'],
    if (q['serviceName'] != null) 'serviceName': q['serviceName'],
    if (q['flow'] != null) 'flow': q['flow'],
    if (q['fp'] != null) 'fingerprint': q['fp'],
    if (q['pbk'] != null) 'publicKey': q['pbk'],
    if (q['sid'] != null) 'shortId': q['sid'],
    if (q['alpn'] != null) 'alpn': q['alpn'],
    if (q['allowInsecure'] == '1' || q['insecure'] == '1') 'insecure': true,
  });
}

Parsed _vmess(String text) {
  final Map<String, dynamic> j;
  try {
    j = jsonDecode(_b64(text.substring('vmess://'.length))) as Map<String, dynamic>;
  } catch (_) {
    throw ParseError('لینک vmess:// خراب است');
  }
  final host = '${j['add'] ?? ''}';
  if (host.isEmpty || j['id'] == null) throw ParseError('در لینک vmess آدرس یا شناسه نیست');
  return Parsed(Proto.v2ray, '${j['ps'] ?? host}'.isEmpty ? host : '${j['ps'] ?? host}', {
    'type': 'vmess',
    'host': host,
    'port': int.tryParse('${j['port']}') ?? 443,
    'uuid': '${j['id']}',
    'alterId': int.tryParse('${j['aid'] ?? 0}') ?? 0,
    'cipher': '${j['scy'] ?? 'auto'}',
    'network': '${j['net'] ?? 'tcp'}',
    'security': '${j['tls'] ?? ''}'.isEmpty ? 'none' : '${j['tls']}',
    if ('${j['sni'] ?? ''}'.isNotEmpty) 'sni': '${j['sni']}',
    if ('${j['host'] ?? ''}'.isNotEmpty) 'wsHost': '${j['host']}',
    if ('${j['path'] ?? ''}'.isNotEmpty) 'path': '${j['path']}',
  });
}

/// Reads an .ovpn file: keeps the whole text (the OpenVPN core needs it) and pulls out the server for display.
Parsed parseOvpn(String text, {String fallbackName = 'OpenVPN'}) {
  final remote = RegExp(r'^\s*remote\s+(\S+)(?:\s+(\d+))?', multiLine: true).firstMatch(text);
  if (remote == null) throw ParseError('در این فایل خط remote نیست؛ فایل .ovpn معتبر نیست');
  final proto = RegExp(r'^\s*proto\s+(\S+)', multiLine: true).firstMatch(text)?.group(1) ?? 'udp';
  return Parsed(Proto.openvpn, fallbackName, {
    'host': remote.group(1)!,
    'port': int.tryParse(remote.group(2) ?? '1194') ?? 1194,
    'transport': proto,
    'ovpn': text,
    'needsAuth': RegExp(r'^\s*auth-user-pass\s*$', multiLine: true).hasMatch(text),
  });
}

/// Subscription body (base64 or plain lines of links) -> list of parsed links; broken lines are skipped.
/// A subscription that is a JSON list of full Xray configs (v2rayN style) -> share links. One server per config: its first proxy
/// outbound, named by the config's "remarks". What sing-box cannot run (shadowsocks over a transport, post-quantum vless
/// encryption, the usage-info entry that points at 127.0.0.1) is left out.
List<String> xrayLinks(dynamic data) {
  const fps = {'chrome', 'firefox', 'safari', 'ios', 'android', 'edge', '360', 'qq', 'random', 'randomized'};
  bool local(Object? a) => '$a' == '127.0.0.1' || '$a' == 'localhost';
  final out = <String>[];
  for (final cfg in data is List ? data : [data]) {
    try {
      if (cfg is! Map) continue;
      Map? ob;
      for (final o in (cfg['outbounds'] as List? ?? const [])) {
        if (o is Map && const ['vless', 'trojan', 'shadowsocks'].contains(o['protocol'])) {
          ob = o;
          break;
        }
      }
      if (ob == null) continue;
      final st = (ob['streamSettings'] as Map?) ?? const {};
      final net = '${st['network'] ?? 'tcp'}';
      final sec = '${st['security'] ?? 'none'}';
      final name = Uri.encodeComponent('${cfg['remarks'] ?? ''}');
      final se = (ob['settings'] as Map?) ?? const {};
      if (ob['protocol'] == 'shadowsocks') {
        final sv = (se['servers'] as List).first as Map;
        if (net != 'tcp' || local(sv['address'])) continue;
        final cred = base64Url.encode(utf8.encode('${sv['method']}:${sv['password']}')).replaceAll('=', '');
        out.add('ss://$cred@${sv['address']}:${sv['port']}#$name');
        continue;
      }
      final String addr, secret;
      final Object port;
      String flow = '';
      if (ob['protocol'] == 'vless') {
        final vn = (se['vnext'] as List).first as Map;
        final user = (vn['users'] as List).first as Map;
        if ('${user['encryption'] ?? 'none'}' != 'none') continue;
        addr = '${vn['address']}';
        port = vn['port'] as Object;
        secret = '${user['id']}';
        flow = '${user['flow'] ?? ''}';
      } else {
        final sv = (se['servers'] as List).first as Map;
        addr = '${sv['address']}';
        port = sv['port'] as Object;
        secret = Uri.encodeComponent('${sv['password']}');
      }
      if (local(addr)) continue;
      final par = <String, String>{'type': net, 'security': sec};
      if (flow.isNotEmpty) par['flow'] = flow;
      final tls = (st['tlsSettings'] as Map?) ?? (st['realitySettings'] as Map?) ?? const {};
      if ('${tls['serverName'] ?? ''}'.isNotEmpty) par['sni'] = '${tls['serverName']}';
      if (fps.contains('${tls['fingerprint']}')) par['fp'] = '${tls['fingerprint']}';
      if (sec == 'reality') {
        par['pbk'] = '${tls['publicKey'] ?? ''}';
        par['sid'] = '${tls['shortId'] ?? ''}';
      }
      if (net == 'httpupgrade') {
        final h = (st['httpupgradeSettings'] as Map?) ?? const {};
        par['host'] = '${h['host'] ?? ''}';
        par['path'] = '${h['path'] ?? '/'}';
      } else if (net == 'ws') {
        final h = (st['wsSettings'] as Map?) ?? const {};
        par['path'] = '${h['path'] ?? '/'}';
        par['host'] = '${(h['headers'] as Map?)?['Host'] ?? ''}';
      } else if (net == 'grpc') {
        par['serviceName'] = '${(st['grpcSettings'] as Map?)?['serviceName'] ?? ''}';
      } else if (net != 'tcp') {
        continue;
      }
      final qs = par.entries.where((e) => e.value.isNotEmpty).map((e) => '${e.key}=${Uri.encodeQueryComponent(e.value)}').join('&');
      out.add('${ob['protocol']}://$secret@$addr:$port?$qs#$name');
    } catch (_) {
      continue;
    }
  }
  return out;
}

List<Parsed> parseSubscription(String body) {
  var text = body.trim();
  if (text.startsWith('[') || text.startsWith('{')) {
    try {
      final fromJson = <Parsed>[];
      for (final l in xrayLinks(jsonDecode(text))) {
        try {
          fromJson.add(parseLink(l));
        } on ParseError {
          continue;
        }
      }
      if (fromJson.isNotEmpty) return fromJson;
    } catch (_) {/* not JSON after all: fall through to the plain reading */}
  }
  if (!text.contains('://')) {
    try {
      text = _b64(text);
    } catch (_) {
      throw ParseError('محتوای اشتراک خوانده نشد');
    }
  }
  final out = <Parsed>[];
  for (final line in const LineSplitter().convert(text)) {
    if (line.trim().isEmpty) continue;
    try {
      out.add(parseLink(line));
    } on ParseError {
      continue;
    }
  }
  if (out.isEmpty) throw ParseError('هیچ لینک معتبری در اشتراک نبود');
  return out;
}

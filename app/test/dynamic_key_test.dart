import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kia_vpn/models/profile.dart';
import 'package:kia_vpn/services/dynamic_key.dart';
import 'package:kia_vpn/services/parsers.dart';
import 'package:kia_vpn/services/singbox_config.dart';

void main() {
  late HttpServer server;
  late String base;
  var mode = 'json';

  setUp(() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    base = 'http://127.0.0.1:${server.port}';
    server.listen((req) {
      req.response.statusCode = mode == 'gone' ? 404 : 200;
      if (mode == 'json') {
        req.response.write(jsonEncode({'server': '1.2.3.4', 'server_port': 8388, 'password': 'pw', 'method': 'chacha20-ietf-poly1305'}));
      } else if (mode == 'ss') {
        req.response.write('ss://${base64.encode(utf8.encode('aes-256-gcm:secret'))}@5.6.7.8:443#x');
      } else if (mode == 'junk') {
        req.response.write('<html>nope</html>');
      }
      req.response.close();
    });
  });
  tearDown(() => server.close(force: true));

  Profile dyn() => Profile(id: '1', name: 'd', proto: Proto.outline, data: {'dynamic': '$base/k', 'host': '127.0.0.1'});

  test('ssconf link is stored as dynamic key', () {
    final p = parseLink('ssconf://example.com/abc#My%20Key');
    expect(p.data['dynamic'], 'https://example.com/abc');
    expect(p.name, 'My Key');
  });

  test('json answer becomes a shadowsocks profile', () async {
    mode = 'json';
    final r = await resolveProfile(dyn());
    expect(r.data['host'], '1.2.3.4');
    expect(r.data['dynamic'], isNull);
    expect(SingBoxConfig.supports(r), isTrue);
    expect(SingBoxConfig.outbound(r)['server_port'], 8388);
  });

  test('ss:// answer works', () async {
    mode = 'ss';
    final r = await resolveProfile(dyn());
    expect(r.data['host'], '5.6.7.8');
    expect(r.data['method'], 'aes-256-gcm');
  });

  test('bad answers give a readable error', () async {
    mode = 'gone';
    expect(resolveProfile(dyn()), throwsA(isA<ParseError>()));
    mode = 'junk';
    expect(resolveProfile(dyn()), throwsA(isA<ParseError>()));
  });
}

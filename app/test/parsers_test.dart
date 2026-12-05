import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kia_vpn/models/profile.dart';
import 'package:kia_vpn/services/parsers.dart';

void main() {
  test('ss link, base64 user info (SIP002)', () {
    final ui = base64Url.encode(utf8.encode('chacha20-ietf-poly1305:pa55')).replaceAll('=', '');
    final p = parseLink('ss://$ui@1.2.3.4:8388/?plugin=v2ray-plugin#My%20Outline');
    expect(p.proto, Proto.outline);
    expect(p.name, 'My Outline');
    expect(p.data['method'], 'chacha20-ietf-poly1305');
    expect(p.data['password'], 'pa55');
    expect(p.data['host'], '1.2.3.4');
    expect(p.data['port'], 8388);
  });

  test('ss link, legacy fully-encoded form', () {
    final b = base64.encode(utf8.encode('aes-256-gcm:secret@example.org:443'));
    final p = parseLink('ss://$b#legacy');
    expect(p.data['host'], 'example.org');
    expect(p.data['port'], 443);
    expect(p.data['method'], 'aes-256-gcm');
  });

  test('ssconf link is kept as a dynamic key', () {
    final p = parseLink('ssconf://example.com/conf/abc#Work');
    expect(p.proto, Proto.outline);
    expect(p.data['dynamic'], 'https://example.com/conf/abc');
    expect(p.name, 'Work');
  });

  test('vless reality link', () {
    final p = parseLink('vless://11111111-2222-3333-4444-555555555555@host.example:443?type=tcp&security=reality&sni=www.x.com&pbk=PUB&sid=ab&flow=xtls-rprx-vision&fp=chrome#Reality');
    expect(p.proto, Proto.v2ray);
    expect(p.data['type'], 'vless');
    expect(p.data['uuid'], '11111111-2222-3333-4444-555555555555');
    expect(p.data['security'], 'reality');
    expect(p.data['publicKey'], 'PUB');
    expect(p.data['flow'], 'xtls-rprx-vision');
    expect(p.name, 'Reality');
  });

  test('vmess link', () {
    final j = base64.encode(utf8.encode(jsonEncode({'v': '2', 'ps': 'vm', 'add': 'h.example', 'port': '8443', 'id': 'uuid-1', 'aid': '0', 'net': 'ws', 'host': 'cdn.example', 'path': '/ws', 'tls': 'tls'})));
    final p = parseLink('vmess://$j');
    expect(p.data['type'], 'vmess');
    expect(p.data['port'], 8443);
    expect(p.data['network'], 'ws');
    expect(p.data['wsHost'], 'cdn.example');
    expect(p.data['security'], 'tls');
  });

  test('trojan link', () {
    final p = parseLink('trojan://pw%40x@t.example:443?sni=t.example#T');
    expect(p.data['password'], 'pw@x');
    expect(p.data['security'], 'tls');
  });

  test('broken input gives a Persian message, not a crash', () {
    expect(() => parseLink(''), throwsA(isA<ParseError>()));
    expect(() => parseLink('hello'), throwsA(isA<ParseError>()));
    expect(() => parseLink('vless://@h:1'), throwsA(isA<ParseError>()));
    expect(() => parseLink('vmess://!!!'), throwsA(isA<ParseError>()));
    expect(() => parseLink('ss://%%%'), throwsA(isA<ParseError>()));
  });

  test('ovpn file', () {
    final p = parseOvpn('client\ndev tun\nproto tcp\nremote vpn.example 443\nauth-user-pass\n');
    expect(p.data['host'], 'vpn.example');
    expect(p.data['port'], 443);
    expect(p.data['transport'], 'tcp');
    expect(p.data['needsAuth'], true);
    expect(() => parseOvpn('client\n'), throwsA(isA<ParseError>()));
  });

  test('subscription: base64 body, bad lines skipped', () {
    final body = base64.encode(utf8.encode('vless://u@a.example:443?security=tls#A\nnot a link\ntrojan://p@b.example:443#B\n'));
    final l = parseSubscription(body);
    expect(l.map((e) => e.name), ['A', 'B']);
    expect(() => parseSubscription('garbage-only'), throwsA(isA<ParseError>()));
  });
}

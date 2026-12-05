import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kia_vpn/models/profile.dart';
import 'package:kia_vpn/models/settings.dart';
import 'package:kia_vpn/services/parsers.dart';
import 'package:kia_vpn/services/singbox_config.dart';

Profile fromLink(String l) {
  final p = parseLink(l);
  return Profile(id: 'x', name: p.name, proto: p.proto, data: p.data);
}

void main() {
  test('vless + reality becomes tls/utls/reality outbound', () {
    final o = SingBoxConfig.outbound(fromLink('vless://u-1@h.example:443?security=reality&sni=www.x.com&pbk=PUB&sid=ab&flow=xtls-rprx-vision&fp=chrome'));
    expect(o['type'], 'vless');
    expect(o['tls']['reality']['public_key'], 'PUB');
    expect(o['tls']['utls']['fingerprint'], 'chrome');
    expect(o['flow'], 'xtls-rprx-vision');
  });

  test('vless over ws carries path and host header', () {
    final o = SingBoxConfig.outbound(fromLink('vless://u@h.example:443?type=ws&security=tls&host=cdn.example&path=%2Fws'));
    expect(o['transport'], {'type': 'ws', 'path': '/ws', 'headers': {'Host': 'cdn.example'}});
    expect(o['tls']['server_name'], 'cdn.example');
  });

  test('plain shadowsocks (Outline) outbound', () {
    final b = base64Url.encode(utf8.encode('chacha20-ietf-poly1305:pw')).replaceAll('=', '');
    final o = SingBoxConfig.outbound(fromLink('ss://$b@1.2.3.4:8388#o'));
    expect(o, containsPair('method', 'chacha20-ietf-poly1305'));
    expect(o['server_port'], 8388);
    expect(o.containsKey('tls'), false);
  });

  test('Android config has one local inbound and routes everything to proxy', () {
    final c = SingBoxConfig.forAndroid(fromLink('trojan://pw@t.example:443#T'), localPort: 20808);
    expect(c['inbounds'][0]['listen'], '127.0.0.1');
    expect(c['inbounds'][0]['listen_port'], 20808);
    expect(c['route']['final'], 'proxy');
  });

  test('Windows TUN: only selected programs use the proxy', () {
    final s = AppSettings(routeMode: RouteMode.apps, selectedApps: [r'C:\Program Files\Telegram\Telegram.exe']);
    final c = SingBoxConfig.forWindowsTun(fromLink('trojan://pw@t.example:443#T'), s);
    expect(c['route']['final'], 'direct');
    expect(c['route']['rules'].last, {'process_name': ['Telegram.exe'], 'outbound': 'proxy'});
  });

  test('Windows TUN: everything except the selected programs', () {
    final s = AppSettings(routeMode: RouteMode.apps, appsInvert: true, selectedApps: ['a.exe']);
    final c = SingBoxConfig.forWindowsTun(fromLink('trojan://pw@t.example:443#T'), s);
    expect(c['route']['final'], 'proxy');
    expect(c['route']['rules'].last, {'process_name': ['a.exe'], 'outbound': 'direct'});
  });

  test('kill switch makes the route strict', () {
    final c = SingBoxConfig.forWindowsTun(fromLink('trojan://pw@t.example:443#T'), AppSettings(killSwitch: true));
    expect(c['inbounds'][0]['strict_route'], true);
  });

  test('profiles of other protocols are not sing-box profiles', () {
    expect(SingBoxConfig.supports(Profile(id: 'a', name: 'n', proto: Proto.pptp, data: {'host': 'h'})), false);
    expect(SingBoxConfig.supports(fromLink('trojan://pw@t.example:443#T')), true);
  });
}

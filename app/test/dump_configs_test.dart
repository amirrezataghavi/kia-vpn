import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kia_vpn/models/profile.dart';
import 'package:kia_vpn/models/settings.dart';
import 'package:kia_vpn/services/parsers.dart';
import 'package:kia_vpn/services/singbox_config.dart';

Profile fromLink(String l) {
  final p = parseLink(l);
  return Profile(id: 'x', name: p.name, proto: p.proto, data: p.data);
}

/// Writes sample configs so the real sing-box binary can `check` them (see tool/check_configs.ps1).
void main() {
  test('dump', () {
    final dir = Directory(Platform.environment['KIA_CFG_DIR'] ?? 'build/cfg')..createSync(recursive: true);
    final b = base64Url.encode(utf8.encode('chacha20-ietf-poly1305:pw')).replaceAll('=', '');
    final links = {
      'ss': 'ss://$b@1.2.3.4:8388#o',
      'vless_reality': 'vless://11111111-2222-3333-4444-555555555555@h.example:443?type=tcp&security=reality&sni=www.x.com&pbk=jNXHt1yRo0vDuchQlIP6Z0ZvjT3KtzVI-T4E7RoLJS0&sid=ab12&flow=xtls-rprx-vision&fp=chrome#r',
      'vless_ws': 'vless://11111111-2222-3333-4444-555555555555@h.example:443?type=ws&security=tls&host=cdn.example&path=%2Fws#w',
      'vless_grpc': 'vless://11111111-2222-3333-4444-555555555555@h.example:443?type=grpc&security=tls&serviceName=svc#g',
      'trojan': 'trojan://pw@t.example:443?sni=t.example#t',
      'vmess': 'vmess://${base64.encode(utf8.encode(jsonEncode({'v': '2', 'ps': 'vm', 'add': 'h.example', 'port': '8443', 'id': '11111111-2222-3333-4444-555555555555', 'aid': '0', 'net': 'ws', 'host': 'cdn.example', 'path': '/ws', 'tls': 'tls'})))}',
    };
    links.forEach((k, l) {
      final p = fromLink(l);
      File('${dir.path}/android_$k.json').writeAsStringSync(SingBoxConfig.encode(SingBoxConfig.forAndroid(p, localPort: 20808)));
      File('${dir.path}/wintun_$k.json').writeAsStringSync(SingBoxConfig.encode(SingBoxConfig.forWindowsTun(p, AppSettings())));
    });
    final p = fromLink(links['trojan']!);
    File('${dir.path}/wintun_apps.json').writeAsStringSync(SingBoxConfig.encode(SingBoxConfig.forWindowsTun(p, AppSettings(routeMode: RouteMode.apps, selectedApps: [r'C:\Apps\Telegram.exe', 'chrome.exe'], killSwitch: true))));
    File('${dir.path}/wintun_apps_invert.json').writeAsStringSync(SingBoxConfig.encode(SingBoxConfig.forWindowsTun(p, AppSettings(routeMode: RouteMode.apps, appsInvert: true, selectedApps: ['a.exe']))));
  });
}

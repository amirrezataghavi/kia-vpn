import 'package:flutter_test/flutter_test.dart';
import 'package:kia_vpn/models/profile.dart';
import 'package:kia_vpn/services/dynamic_key.dart';
import 'package:kia_vpn/services/parsers.dart';
import 'package:kia_vpn/services/softether.dart';

const _pem = '-----BEGIN CERTIFICATE-----\nMIIBfake\n-----END CERTIFICATE-----';

Profile _se(Map<String, dynamic> d) => Profile(id: '1', name: 'se', proto: Proto.softether, data: d);

void main() {
  test('server, hub, name and password become an OpenVPN profile with the server certificate', () async {
    var asked = <int>[];
    final p = await softEtherToOpenVpn(
      _se({'host': '203.0.113.9', 'port': 1194, 'hub': 'VPN', 'username': 'alice', 'password': 'pw', 'transport': 'udp'}),
      fetch: (h, ports) async {
        asked = ports;
        expect(h, '203.0.113.9');
        return _pem;
      },
    );
    final o = p.data['ovpn'] as String;
    expect(o, contains('remote 203.0.113.9 1194'));
    expect(o, contains('proto udp'));
    expect(o, contains('auth-user-pass'));
    expect(o, contains('<ca>\n$_pem\n</ca>'));
    expect(p.data['username'], 'alice@VPN'); // the hub is chosen through the user name
    expect(p.data['password'], 'pw');
    expect(asked, [443, 992, 5555]);
    expect(p.proto, Proto.softether);
  });

  test('TCP is asked for with proto tcp-client, no hub keeps the plain name', () async {
    final p = await softEtherToOpenVpn(_se({'host': 'h', 'port': 443, 'hub': '', 'username': 'u', 'password': 'x', 'transport': 'tcp'}), fetch: (h, p) async => _pem);
    expect(p.data['ovpn'], contains('proto tcp-client'));
    expect(p.data['username'], 'u');
  });

  test('a name that already has @hub is not changed', () async {
    final p = await softEtherToOpenVpn(_se({'host': 'h', 'port': 1194, 'hub': 'VPN', 'username': 'u@OTHER', 'password': 'x'}), fetch: (h, p) async => _pem);
    expect(p.data['username'], 'u@OTHER');
  });

  test('without a server address it explains what is missing', () async {
    expect(() => softEtherToOpenVpn(_se({'host': '', 'port': 1194}), fetch: (h, p) async => _pem), throwsA(isA<ParseError>()));
  });

  test('the OpenVPN text is readable by the same parser the app uses for .ovpn files', () {
    final t = softEtherOvpn(host: 'h.example', port: 1194, transport: 'udp', certPem: _pem);
    final parsed = parseOvpn(t);
    expect(parsed.data['host'], 'h.example');
    expect(parsed.data['port'], 1194);
  });

  test('resolveProfile builds the OpenVPN text for SoftEther but leaves a ready one alone', () async {
    final ready = _se({'host': 'h', 'port': 1194, 'ovpn': 'client\nremote h 1194\n'});
    expect((await resolveProfile(ready)).data['ovpn'], 'client\nremote h 1194\n');
  });
}

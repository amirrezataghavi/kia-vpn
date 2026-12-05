import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kia_vpn/models/profile.dart';
import 'package:kia_vpn/models/settings.dart';
import 'package:kia_vpn/services/vpn_engine.dart';
import 'package:kia_vpn/services/windows_engine.dart';

class _FakeProxy implements SystemProxy {
  final calls = <String>[];
  @override
  Future<void> enable(String hostPort) async => calls.add('on $hostPort');
  @override
  Future<void> restore() async => calls.add('restore');
}

void main() {
  final exe = Platform.environment['KIA_SINGBOX'];
  final skip = exe == null || !File(exe).existsSync() ? 'set KIA_SINGBOX to a sing-box.exe path to run this test' : null;

  test('needsTun: only selected apps or kill switch', () {
    expect(WindowsEngine.needsTun(AppSettings()), isFalse);
    expect(WindowsEngine.needsTun(AppSettings(killSwitch: true)), isTrue);
    expect(WindowsEngine.needsTun(AppSettings(routeMode: RouteMode.apps, selectedApps: ['C:\a.exe'])), isTrue);
    expect(WindowsEngine.needsTun(AppSettings(routeMode: RouteMode.apps)), isFalse);
  });

  test('connects in system-proxy mode, reports stats, restores the proxy on disconnect', () async {
    final dir = Directory.systemTemp.createTempSync('kia_win_');
    final proxy = _FakeProxy();
    final eng = WindowsEngine(singBoxPath: exe, proxy: proxy, dataDir: dir.path);
    final events = <EngineEvent>[];
    final sub = eng.events.listen(events.add);
    final p = Profile(id: '1', name: 't', proto: Proto.outline, data: {'type': 'shadowsocks', 'host': '127.0.0.1', 'port': 9, 'method': 'aes-256-gcm', 'password': 'x'});

    await eng.connect(p, AppSettings());
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(events.map((e) => e.status), contains(VpnStatus.connected));
    expect(proxy.calls.single, startsWith('on 127.0.0.1:'));
    await Future<void>.delayed(const Duration(milliseconds: 2300));
    expect(events.any((e) => e.stats != null), isTrue);

    await eng.disconnect();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(proxy.calls.last, 'restore');
    expect(events.last.status, VpnStatus.disconnected);
    await sub.cancel();
    dir.deleteSync(recursive: true);
  }, skip: skip, timeout: const Timeout(Duration(seconds: 60)));

  test('ping returns null for a closed port', () async {
    final eng = WindowsEngine(singBoxPath: 'x', proxy: _FakeProxy(), dataDir: Directory.systemTemp.createTempSync('kia_win_').path);
    final p = Profile(id: '1', name: 't', proto: Proto.outline, data: {'host': '127.0.0.1', 'port': 9});
    expect(await eng.ping(p), isNull);
  });
}

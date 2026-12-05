import 'package:flutter/material.dart';

enum RouteMode { all, apps }

/// Which apps are routed. In [RouteMode.apps] with [appsInvert] false only the listed apps use the VPN;
/// with true the listed apps go direct and everything else uses the VPN.
class AppSettings {
  AppSettings({
    this.themeMode = ThemeMode.system,
    this.locale = 'fa',
    this.autoStart = false,
    this.autoConnect = false,
    this.killSwitch = false,
    this.dnsLeakProtection = true,
    this.routeMode = RouteMode.all,
    this.appsInvert = false,
    List<String>? selectedApps,
    this.dns = '1.1.1.1',
    this.lastProfileId,
  }) : selectedApps = selectedApps ?? [];

  ThemeMode themeMode;
  String locale; // one of the codes in core/strings.dart `languages`
  bool autoStart; // start the app with the system; OFF by default, the user ticks it
  bool autoConnect; // connect the last profile when the app opens
  bool killSwitch;
  bool dnsLeakProtection;
  RouteMode routeMode;
  bool appsInvert;
  List<String> selectedApps; // package names on Android, exe paths on Windows
  String dns;
  String? lastProfileId;

  Map<String, dynamic> toJson() => {
        'themeMode': themeMode.name,
        'locale': locale,
        'autoStart': autoStart,
        'autoConnect': autoConnect,
        'killSwitch': killSwitch,
        'dnsLeakProtection': dnsLeakProtection,
        'routeMode': routeMode.name,
        'appsInvert': appsInvert,
        'selectedApps': selectedApps,
        'dns': dns,
        'lastProfileId': lastProfileId,
      };

  factory AppSettings.fromJson(Map<String, dynamic> j) => AppSettings(
        themeMode: ThemeMode.values.firstWhere((m) => m.name == j['themeMode'], orElse: () => ThemeMode.system),
        locale: const {'fa', 'en', 'ar', 'tr', 'ru', 'zh', 'fr', 'es', 'pt'}.contains(j['locale']) ? j['locale'] as String : 'fa',
        autoStart: j['autoStart'] == true,
        autoConnect: j['autoConnect'] == true,
        killSwitch: j['killSwitch'] == true,
        dnsLeakProtection: j['dnsLeakProtection'] != false,
        routeMode: RouteMode.values.firstWhere((m) => m.name == j['routeMode'], orElse: () => RouteMode.all),
        appsInvert: j['appsInvert'] == true,
        selectedApps: List<String>.from((j['selectedApps'] as List?) ?? const []),
        dns: (j['dns'] as String?) ?? '1.1.1.1',
        lastProfileId: j['lastProfileId'] as String?,
      );
}

import 'dart:convert';
import 'dart:io';

/// The six protocol tabs of the app.
enum Proto { outline, v2ray, openvpn, softether, pptp, l2tp }

extension ProtoInfo on Proto {
  /// The tabs the user sees. Phones cannot dial SoftEther, PPTP or L2TP themselves, so Android only shows the other three.
  static List<Proto> get shown =>
      Platform.isAndroid ? const [Proto.outline, Proto.v2ray, Proto.openvpn] : Proto.values;

  String get title => const {
        Proto.outline: 'Outline',
        Proto.v2ray: 'V2Ray',
        Proto.openvpn: 'OpenVPN',
        Proto.softether: 'SoftEther',
        Proto.pptp: 'PPTP',
        Proto.l2tp: 'L2TP',
      }[this]!;

  /// Whether the OS-wide, app-by-app routing can be applied to this protocol.
  bool get supportsPerApp => this == Proto.outline || this == Proto.v2ray || this == Proto.openvpn || this == Proto.softether;
}

class Profile {
  Profile({
    required this.id,
    required this.name,
    required this.proto,
    required this.data,
    DateTime? createdAt,
    this.pingMs,
    this.group,
    this.subUrl,
  }) : createdAt = createdAt ?? DateTime.now();

  final String id;
  String name;
  final Proto proto;

  /// Everything the engine needs, by protocol (see services/parsers.dart for the keys).
  final Map<String, dynamic> data;
  final DateTime createdAt;
  int? pingMs;

  /// The list (category) this server belongs to: the name the user typed when adding a subscription.
  String? group;

  /// The subscription address the server came from; used to update the whole list later.
  String? subUrl;

  String get server => (data['host'] ?? '') + (data['port'] != null ? ':${data['port']}' : '');

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'proto': proto.name,
        'data': data,
        'createdAt': createdAt.toIso8601String(),
        'pingMs': pingMs,
        if (group != null) 'group': group,
        if (subUrl != null) 'subUrl': subUrl,
      };

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
        id: j['id'] as String,
        name: j['name'] as String,
        proto: Proto.values.firstWhere((p) => p.name == j['proto'], orElse: () => Proto.v2ray),
        data: Map<String, dynamic>.from(j['data'] as Map),
        createdAt: DateTime.tryParse(j['createdAt'] as String? ?? ''),
        pingMs: j['pingMs'] as int?,
        group: j['group'] as String?,
        subUrl: j['subUrl'] as String?,
      );

  @override
  String toString() => jsonEncode(toJson());
}

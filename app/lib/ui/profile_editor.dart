import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/strings.dart';
import '../models/profile.dart';
import '../services/parsers.dart';
import '../services/subscription.dart';
import '../services/qr_reader.dart';
import '../state/app_state.dart';

/// One screen to add or edit a profile; the inputs change with the protocol tab.
class ProfileEditorPage extends StatefulWidget {
  const ProfileEditorPage({super.key, required this.proto, this.existing});
  final Proto proto;
  final Profile? existing;
  @override
  State<ProfileEditorPage> createState() => _ProfileEditorPageState();
}

class _ProfileEditorPageState extends State<ProfileEditorPage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _link = TextEditingController(); // link / subscription URL / pasted .ovpn
  final _f = <String, TextEditingController>{};
  bool _manual = false;
  bool _busy = false;
  bool _mppe = true;
  bool _tcp = false;
  String _v2type = 'vless';
  String _v2sec = 'tls';
  String? _ovpn; // text of the chosen .ovpn
  String? _err;

  TextEditingController f(String k) => _f.putIfAbsent(k, () => TextEditingController());
  Proto get proto => widget.proto;
  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _name.text = e.name;
      _manual = true;
      e.data.forEach((k, v) {
        if (v is String || v is num) f(k).text = '$v';
      });
      _mppe = e.data['mppe'] != false;
      _tcp = e.data['transport'] == 'tcp';
      _v2type = '${e.data['type'] ?? 'vless'}';
      _v2sec = '${e.data['security'] ?? 'tls'}';
      _ovpn = e.data['ovpn'] as String?;
    } else if (proto == Proto.softether || proto == Proto.pptp || proto == Proto.l2tp) {
      _manual = true; // these have no share link: fields only
      if (proto == Proto.softether) f('port').text = '1194';
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _link.dispose();
    for (final c in _f.values) {
      c.dispose();
    }
    super.dispose();
  }

  S get s => S.of(context.read<AppState>().settings.locale);

  String? _req(String? v) => (v == null || v.trim().isEmpty) ? s.t('required') : null;
  String? _port(String? v) {
    final n = int.tryParse((v ?? '').trim());
    return (n == null || n < 1 || n > 65535) ? s.t('badPort') : null;
  }

  Future<void> _pasteClipboard() async {
    final d = await Clipboard.getData('text/plain');
    if (d?.text != null) setState(() => _link.text = d!.text!.trim());
  }

  /// Some devices (TVs) have no file chooser at all; show a message instead of crashing.
  Future<List<PlatformFile>?> _pick(FileType type) async {
    try {
      return await FilePicker.pickFiles(type: type);
    } catch (_) {
      if (mounted) setState(() => _err = 'روی این دستگاه انتخاب فایل ممکن نیست؛ لینک را تایپ یا Paste کن');
      return null;
    }
  }

  Future<void> _pickQr() async {
    final r = await _pick(FileType.image);
    if (r == null || r.isEmpty) return;
    final text = decodeQr(await r.first.readAsBytes());
    setState(() {
      if (text == null) {
        _err = s.t('qrFail');
      } else {
        _err = null;
        _link.text = text.trim();
      }
    });
  }

  Future<void> _pickOvpn() async {
    // Android has no file type for .ovpn, so an extension filter greys the file out; accept any file instead.
    final r = await _pick(FileType.any);
    if (r == null || r.isEmpty) return;
    final file = r.first;
    final bytes = await file.readAsBytes();
    setState(() {
      _ovpn = utf8.decode(bytes, allowMalformed: true);
      if (_name.text.isEmpty) _name.text = file.name.replaceAll(RegExp(r'\.[^.]+$'), '');
    });
  }

  Future<void> _save() async {
    setState(() => _err = null);
    final st = context.read<AppState>();
    try {
      setState(() => _busy = true);
      final out = <Profile>[];
      Profile mk(Parsed p, {String? name}) => Profile(id: st.newId(), name: (name != null && name.trim().isNotEmpty) ? name.trim() : p.name, proto: proto, data: p.data);

      if (_isEdit) {
        if (!(_form.currentState?.validate() ?? false)) return;
        final e = widget.existing!;
        e.name = _name.text.trim().isEmpty ? e.name : _name.text.trim();
        final d = _manualData();
        e.data
          ..clear()
          ..addAll(d);
        await st.updateProfile(e);
        if (mounted) Navigator.pop(context);
        return;
      }

      if (proto == Proto.openvpn) {
        final text = _ovpn ?? (_link.text.contains('remote ') ? _link.text : null);
        if (text == null) throw ParseError(s.t('ovpnPick'));
        final p = parseOvpn(text, fallbackName: _name.text.trim().isEmpty ? 'OpenVPN' : _name.text.trim());
        p.data['username'] = f('username').text.trim();
        p.data['password'] = f('password').text;
        out.add(mk(p, name: _name.text));
      } else if (_manual) {
        if (!(_form.currentState?.validate() ?? false)) return;
        final d = _manualData();
        out.add(Profile(id: st.newId(), name: _name.text.trim().isEmpty ? '${d['host']}' : _name.text.trim(), proto: proto, data: d));
      } else {
        final t = _link.text.trim();
        if (t.isEmpty) throw ParseError(s.t('required'));
        if (t.startsWith('http://') || t.startsWith('https://')) {
          final groupName = _name.text.trim().isEmpty ? (Uri.tryParse(t)?.host ?? 'Subscription') : _name.text.trim();
          for (final p in await fetchSubscription(t)) {
            out.add(mk(p)..group = groupName..subUrl = t);
          }
        } else {
          final lines = t.split(RegExp(r'[\r\n]+')).map((x) => x.trim()).where((x) => x.contains('://')).toList();
          if (lines.isEmpty) throw ParseError('این لینک شناخته نشد. باید با ss:// یا vless:// یا vmess:// یا trojan:// شروع شود');
          for (final l in lines) {
            final p = parseLink(l);
            if (proto == Proto.outline && p.proto != Proto.outline) throw ParseError('این لینک Outline نیست؛ تب V2Ray را انتخاب کن');
            out.add(Profile(
              id: st.newId(),
              name: (lines.length == 1 && _name.text.trim().isNotEmpty) ? _name.text.trim() : p.name,
              proto: proto,
              data: p.data,
              group: (lines.length > 1 && _name.text.trim().isNotEmpty) ? _name.text.trim() : null,
            ));
          }
        }
      }
      await st.addProfiles(out);
      if (!mounted) return;
      if (out.length > 1) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('added', {'n': '${out.length}'}))));
      Navigator.pop(context);
    } on ParseError catch (e) {
      setState(() => _err = e.message);
    } catch (e) {
      setState(() => _err = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Map<String, dynamic> _manualData() {
    String v(String k) => f(k).text.trim();
    int? n(String k) => int.tryParse(v(k));
    switch (proto) {
      case Proto.outline:
        return {'type': 'shadowsocks', 'host': v('host'), 'port': n('port'), 'method': v('method').isEmpty ? 'chacha20-ietf-poly1305' : v('method'), 'password': f('password').text};
      case Proto.v2ray:
        return {
          'type': _v2type,
          'host': v('host'),
          'port': n('port'),
          if (_v2type == 'trojan') 'password': f('password').text else 'uuid': v('uuid'),
          'network': v('network').isEmpty ? 'tcp' : v('network'),
          'security': _v2sec,
          if (v('sni').isNotEmpty) 'sni': v('sni'),
          if (v('path').isNotEmpty) 'path': v('path'),
          if (v('wsHost').isNotEmpty) 'wsHost': v('wsHost'),
        };
      case Proto.openvpn:
        return {...?widget.existing?.data, 'username': v('username'), 'password': f('password').text};
      case Proto.softether:
        return {'host': v('host'), 'port': n('port') ?? 1194, 'hub': v('hub'), 'username': v('username'), 'password': f('password').text, 'transport': _tcp ? 'tcp' : 'udp'};
      case Proto.pptp:
        return {'host': v('host'), 'username': v('username'), 'password': f('password').text, 'mppe': _mppe};
      case Proto.l2tp:
        return {'host': v('host'), 'username': v('username'), 'password': f('password').text, 'psk': f('psk').text};
    }
  }

  Widget _field(String key, String label, {bool pass = false, bool port = false, bool required = true, bool ltr = true, int lines = 1}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: f(key),
          obscureText: pass,
          maxLines: pass ? 1 : lines,
          textDirection: ltr ? TextDirection.ltr : null,
          keyboardType: port ? TextInputType.number : null,
          validator: port ? _port : (required ? _req : null),
          decoration: InputDecoration(labelText: label),
        ),
      );

  List<Widget> _manualFields() {
    switch (proto) {
      case Proto.outline:
        return [_field('host', s.t('server')), _field('port', s.t('port'), port: true), _field('method', 'Method (chacha20-ietf-poly1305)', required: false), _field('password', s.t('password'), pass: true)];
      case Proto.v2ray:
        return [
          DropdownButtonFormField<String>(
            initialValue: _v2type,
            items: [for (final t in ['vless', 'vmess', 'trojan']) DropdownMenuItem(value: t, child: Text(t))],
            onChanged: (v) => setState(() => _v2type = v ?? 'vless'),
            decoration: const InputDecoration(labelText: 'Protocol'),
          ),
          const SizedBox(height: 12),
          _field('host', s.t('server')),
          _field('port', s.t('port'), port: true),
          if (_v2type == 'trojan') _field('password', s.t('password'), pass: true) else _field('uuid', 'UUID'),
          DropdownButtonFormField<String>(
            initialValue: _v2sec,
            items: [for (final t in ['none', 'tls', 'reality']) DropdownMenuItem(value: t, child: Text(t))],
            onChanged: (v) => setState(() => _v2sec = v ?? 'tls'),
            decoration: const InputDecoration(labelText: 'Security'),
          ),
          const SizedBox(height: 12),
          _field('network', 'Network (tcp / ws / grpc)', required: false),
          _field('sni', 'SNI', required: false),
          _field('path', 'Path', required: false),
        ];
      case Proto.openvpn:
        return [_field('username', s.t('username'), required: false), _field('password', s.t('password'), pass: true, required: false)];
      case Proto.softether:
        return [
          _field('host', s.t('server')),
          _field('port', 'Port (1194)', port: true, required: false),
          _field('hub', s.t('hub'), required: false),
          _field('username', s.t('username')),
          _field('password', s.t('password'), pass: true),
          SwitchListTile(contentPadding: EdgeInsets.zero, value: _tcp, onChanged: (v) => setState(() => _tcp = v), title: const Text('TCP (UDP is the default)')),
        ];
      case Proto.pptp:
        return [
          _field('host', s.t('server')),
          _field('username', s.t('username')),
          _field('password', s.t('password'), pass: true),
          SwitchListTile(contentPadding: EdgeInsets.zero, value: _mppe, onChanged: (v) => setState(() => _mppe = v), title: Text(s.t('mppe'))),
        ];
      case Proto.l2tp:
        return [_field('host', s.t('server')), _field('username', s.t('username')), _field('password', s.t('password'), pass: true), _field('psk', s.t('psk'), pass: true, required: false)];
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final s = S.of(st.settings.locale);
    final hasLink = proto == Proto.outline || proto == Proto.v2ray;
    final isOvpn = proto == Proto.openvpn;
    final android = defaultTargetPlatform == TargetPlatform.android;
    return Directionality(
      textDirection: isRtl(st.settings.locale) ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(title: Text('${_isEdit ? s.t('editProfile') : s.t('newProfile')} · ${proto.title}')),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Form(
              key: _form,
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 28), children: [
                if ((proto == Proto.pptp || proto == Proto.l2tp) && android)
                  Container(margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: Colors.orange.withOpacity(0.12), borderRadius: BorderRadius.circular(12)), child: Text(s.t('notOnAndroid'), style: const TextStyle(height: 1.7))),
                Padding(padding: const EdgeInsets.only(bottom: 12), child: TextFormField(controller: _name, decoration: InputDecoration(labelText: s.t('name'), hintText: s.t('nameHint')))),
                if (hasLink && !_isEdit) ...[
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<bool>(
                      showSelectedIcon: false,
                      segments: [ButtonSegment(value: false, label: Text(s.t('pasteLink'))), ButtonSegment(value: true, label: Text(s.t('manual')))],
                      selected: {_manual},
                      onSelectionChanged: (v) => setState(() => _manual = v.first),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                if (hasLink && !_manual && !_isEdit) ...[
                  TextField(controller: _link, minLines: 3, maxLines: 6, textDirection: TextDirection.ltr, decoration: InputDecoration(hintText: s.t('linkHint'))),
                  const SizedBox(height: 6),
                  const Text('ss://   vless://   vmess://   trojan://   https://(subscription)', textDirection: TextDirection.ltr, style: TextStyle(fontSize: 12, color: Colors.grey)),
                  const SizedBox(height: 8),
                  Text(s.t('subscriptionHint'), style: TextStyle(color: Theme.of(context).hintColor, fontSize: 12.5, height: 1.7)),
                  const SizedBox(height: 10),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    OutlinedButton.icon(onPressed: _pasteClipboard, icon: const Icon(Icons.content_paste_rounded), label: Text(s.t('fromClipboard'))),
                    OutlinedButton.icon(onPressed: _pickQr, icon: const Icon(Icons.qr_code_2_rounded), label: Text(s.t('fromQr'))),
                  ]),
                ],
                if (isOvpn && !_isEdit) ...[
                  OutlinedButton.icon(onPressed: _pickOvpn, icon: const Icon(Icons.upload_file_rounded), label: Text(_ovpn == null ? s.t('ovpnPick') : '✓ ${s.t('ovpnPick')}')),
                  const SizedBox(height: 12),
                ],
                if (_manual || isOvpn) ..._manualFields(),
                if (_err != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_err!, style: const TextStyle(color: Color(0xFFC0392B), height: 1.7))),
                const SizedBox(height: 16),
                FilledButton(onPressed: _busy ? null : _save, child: _busy ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4)) : Text(s.t('save'))),
                if (_isEdit) ...[
                  const SizedBox(height: 10),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFC0392B)),
                    onPressed: () async {
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (_) => AlertDialog(title: Text(s.t('deleteAsk')), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: Text(s.t('cancel'))), TextButton(onPressed: () => Navigator.pop(context, true), child: Text(s.t('delete')))]),
                      );
                      if (ok == true && context.mounted) {
                        await st.deleteProfile(widget.existing!);
                        if (context.mounted) Navigator.pop(context);
                      }
                    },
                    child: Text(s.t('delete')),
                  ),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

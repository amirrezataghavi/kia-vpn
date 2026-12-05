import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/strings.dart';
import '../services/vpn_engine.dart';
import '../state/app_state.dart';

/// Pick which installed apps use the VPN (or, inverted, which ones bypass it).
class AppsPage extends StatefulWidget {
  const AppsPage({super.key});
  @override
  State<AppsPage> createState() => _AppsPageState();
}

class _AppsPageState extends State<AppsPage> {
  List<AppInfo>? _all;
  String _q = '';

  @override
  void initState() {
    super.initState();
    context.read<AppState>().engine.installedApps().then((v) {
      v.sort((a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()));
      if (mounted) setState(() => _all = v);
    });
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final s = S.of(st.settings.locale);
    final sel = st.settings.selectedApps;
    final shown = (_all ?? const <AppInfo>[]).where((a) => a.label.toLowerCase().contains(_q.toLowerCase())).toList();
    return Directionality(
      textDirection: isRtl(st.settings.locale) ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(title: Text(s.t('manageApps'))),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Column(children: [
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: [ButtonSegment(value: false, label: Text(s.t('appsOnlyThese'), textAlign: TextAlign.center)), ButtonSegment(value: true, label: Text(s.t('appsExceptThese'), textAlign: TextAlign.center))],
                  selected: {st.settings.appsInvert},
                  onSelectionChanged: (v) {
                    st.settings.appsInvert = v.first;
                    st.saveSettings();
                  },
                ),
              ),
              const SizedBox(height: 10),
              TextField(decoration: InputDecoration(hintText: s.t('searchApps'), prefixIcon: const Icon(Icons.search_rounded)), onChanged: (v) => setState(() => _q = v)),
              Row(children: [
                TextButton(
                  onPressed: () {
                    for (final a in shown) {
                      if (!sel.contains(a.id)) sel.add(a.id);
                    }
                    st.saveSettings();
                  },
                  child: Text(s.t('selectAll')),
                ),
                TextButton(
                  onPressed: () {
                    sel.clear();
                    st.saveSettings();
                  },
                  child: Text(s.t('clearAll')),
                ),
                const Spacer(),
                Text(s.t('appsCount', {'n': '${sel.length}'}), style: TextStyle(color: Theme.of(context).hintColor, fontSize: 13)),
              ]),
            ]),
          ),
          Expanded(
            child: _all == null
                ? const Center(child: CircularProgressIndicator())
                : ListView.builder(
                    itemCount: shown.length,
                    itemBuilder: (_, i) {
                      final a = shown[i];
                      return CheckboxListTile(
                        value: sel.contains(a.id),
                        title: Text(a.label),
                        subtitle: Text(a.id, textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 11)),
                        onChanged: (v) {
                          v == true ? sel.add(a.id) : sel.remove(a.id);
                          st.saveSettings();
                        },
                      );
                    },
                  ),
          ),
        ]),
      ),
    );
  }
}

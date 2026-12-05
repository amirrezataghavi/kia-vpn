import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/strings.dart';
import '../services/windows_engine.dart';
import '../state/app_state.dart';

/// Windows only: without administrator rights only programs that obey the Windows proxy are covered.
/// Offers to restart the app elevated (one UAC prompt) so everything goes through the tunnel.
Future<void> askAdminIfNeeded(BuildContext context) async {
  if (!Platform.isWindows) return;
  if (await WindowsEngine.isAdmin()) return;
  if (!context.mounted) return;
  final locale = context.read<AppState>().settings.locale;
  final s = S.of(locale);
  final yes = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => Directionality(
      textDirection: isRtl(locale) ? TextDirection.rtl : TextDirection.ltr,
      child: AlertDialog(
        title: Text(s.t('adminTitle')),
        content: Text(s.t('adminBody')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(s.t('adminNo'))),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(s.t('adminYes'))),
        ],
      ),
    ),
  );
  if (yes != true) return;
  if (await WindowsEngine.relaunchAsAdmin()) {
    exit(0);
  }
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('adminDenied'))));
  }
}

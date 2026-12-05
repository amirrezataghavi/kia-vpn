import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'core/strings.dart';
import 'core/theme.dart';
import 'services/android_engine.dart';
import 'services/storage.dart';
import 'services/windows_engine.dart';
import 'services/vpn_engine.dart';
import 'state/app_state.dart';
import 'ui/splash_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await Storage.open();
  final VpnEngine engine = kIsWeb
      ? PreviewEngine()
      : switch (defaultTargetPlatform) {
          TargetPlatform.android => AndroidEngine(),
          TargetPlatform.windows => WindowsEngine(),
          _ => PreviewEngine(),
        };
  final state = AppState(store, engine);
  runApp(ChangeNotifierProvider.value(value: state, child: const KiaApp()));
}

class KiaApp extends StatelessWidget {
  const KiaApp({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>().settings;
    return MaterialApp(
      title: 'Kia VPN',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: s.themeMode,
      locale: Locale(localeParts(s.locale).lang, localeParts(s.locale).country),
      supportedLocales: const [Locale('fa'), Locale('en'), Locale('ar'), Locale('tr'), Locale('ru'), Locale('zh'), Locale('fr'), Locale('es'), Locale('pt', 'BR')],
      localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
      home: const SplashGate(),
    );
  }
}

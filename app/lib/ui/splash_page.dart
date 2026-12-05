import 'dart:async';

import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import 'admin_prompt.dart';
import 'home_page.dart';

/// Opening screen: the logo fades in and settles, then the app opens.
class SplashGate extends StatefulWidget {
  const SplashGate({super.key});

  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..forward();
  bool _done = false;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer(const Duration(milliseconds: 1700), () {
      if (!mounted) return;
      setState(() => _done = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        askAdminIfNeeded(context).then((_) {
          if (mounted) context.read<AppState>().autoConnectIfWanted();
        });
      });
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 400),
      child: _done ? const HomePage() : _Splash(animation: _c),
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash({required this.animation});
  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final fade = CurvedAnimation(parent: animation, curve: const Interval(0, .7, curve: Curves.easeOut));
    final pop = CurvedAnimation(parent: animation, curve: Curves.easeOutBack);
    final textFade = CurvedAnimation(parent: animation, curve: const Interval(.45, 1, curve: Curves.easeOut));
    return Scaffold(
      key: const ValueKey('splash'),
      backgroundColor: dark ? const Color(0xFF171B18) : Colors.white,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FadeTransition(
              opacity: fade,
              child: ScaleTransition(
                scale: Tween<double>(begin: .78, end: 1).animate(pop),
                child: Image.asset('assets/logo.png', width: 132, height: 132, filterQuality: FilterQuality.high),
              ),
            ),
            const SizedBox(height: 22),
            FadeTransition(
              opacity: textFade,
              child: Text(
                'Kia VPN',
                textDirection: TextDirection.ltr,
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: .5, color: dark ? Kia.greenDark : Kia.green),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

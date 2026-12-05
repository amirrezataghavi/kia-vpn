import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../services/vpn_engine.dart';

/// The big round button: the one thing the user needs on the main screen.
class ConnectButton extends StatefulWidget {
  const ConnectButton({super.key, required this.status, required this.enabled, required this.onTap});
  final VpnStatus status;
  final bool enabled;
  final VoidCallback onTap;

  @override
  State<ConnectButton> createState() => _ConnectButtonState();
}

class _ConnectButtonState extends State<ConnectButton> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(ConnectButton old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (widget.status == VpnStatus.connecting && !reduce) {
      if (!_pulse.isAnimating) _pulse.repeat();
    } else {
      _pulse.stop();
      _pulse.value = 0;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final on = widget.status == VpnStatus.connected;
    final busy = widget.status == VpnStatus.connecting;
    final bad = widget.status == VpnStatus.failed;
    final base = dark ? Kia.greenDark : Kia.green;
    final c = bad ? Kia.bad : base;
    final fill = on ? base : Theme.of(context).cardTheme.color!;
    final icon = on ? Colors.white : (widget.enabled ? c : Theme.of(context).disabledColor);
    return Semantics(
      button: true,
      enabled: widget.enabled,
      label: on || busy ? 'disconnect' : 'connect',
      child: GestureDetector(
        onTap: widget.enabled ? widget.onTap : null,
        child: AnimatedBuilder(
          animation: _pulse,
          builder: (_, __) {
            final t = _pulse.value;
            return SizedBox(
              width: 196,
              height: 196,
              child: Stack(alignment: Alignment.center, children: [
                if (busy) Container(width: 150 + 46 * t, height: 150 + 46 * t, decoration: BoxDecoration(shape: BoxShape.circle, color: base.withOpacity(0.18 * (1 - t)))),
                if (on) Container(width: 188, height: 188, decoration: BoxDecoration(shape: BoxShape.circle, color: base.withOpacity(0.14))),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  width: 150,
                  height: 150,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: fill,
                    border: Border.all(color: widget.enabled ? c : Theme.of(context).dividerColor, width: 3),
                    boxShadow: on ? [BoxShadow(color: base.withOpacity(0.35), blurRadius: 28, offset: const Offset(0, 10))] : const [],
                  ),
                  child: Icon(busy ? Icons.more_horiz_rounded : Icons.power_settings_new_rounded, size: 64, color: icon),
                ),
              ]),
            );
          },
        ),
      ),
    );
  }
}

import 'package:flutter/widgets.dart';
import '../config/app_config.dart';

/// Tracks user inactivity and background-to-foreground transitions.
/// Automatically locks/invalidates the active session if idle time exceeds `AppConfig.idleTimeout`.
class SessionTimeoutGuard extends StatefulWidget {
  const SessionTimeoutGuard({
    super.key,
    required this.isAuthenticated,
    required this.onSessionTimeout,
    required this.child,
  });

  final bool isAuthenticated;
  final VoidCallback onSessionTimeout;
  final Widget child;

  @override
  State<SessionTimeoutGuard> createState() => _SessionTimeoutGuardState();
}

class _SessionTimeoutGuardState extends State<SessionTimeoutGuard> with WidgetsBindingObserver {
  DateTime _lastInteraction = DateTime.now();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didUpdateWidget(covariant SessionTimeoutGuard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isAuthenticated && widget.isAuthenticated) {
      _lastInteraction = DateTime.now();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!widget.isAuthenticated) return;
    if (state == AppLifecycleState.resumed) {
      final Duration elapsed = DateTime.now().difference(_lastInteraction);
      if (elapsed >= AppConfig.idleTimeout) {
        widget.onSessionTimeout();
      }
    } else if (state == AppLifecycleState.paused) {
      _lastInteraction = DateTime.now();
    }
  }

  void _recordActivity() {
    if (!widget.isAuthenticated) return;
    final DateTime now = DateTime.now();
    if (now.difference(_lastInteraction) >= AppConfig.idleTimeout) {
      widget.onSessionTimeout();
      return;
    }
    _lastInteraction = now;
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _recordActivity(),
      child: widget.child,
    );
  }
}

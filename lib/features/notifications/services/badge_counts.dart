import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/session_service.dart';
import '../../../core/services/viewer.dart';

/// PR-UAT-V4-004: unread counts for the header bell and messages icons.
///
/// One shared source for the header and the Panel, so both always show the
/// same numbers: [alerts] = unread notifications that are not direct
/// messages, [messages] = unread direct messages. Refreshed when the app
/// comes back to the foreground, every minute while open, and whenever a
/// screen calls [refresh] (e.g. after closing Notifications or Messages).
class BadgeCounts extends ChangeNotifier with WidgetsBindingObserver {
  BadgeCounts._();

  static final BadgeCounts instance = BadgeCounts._();

  int alerts = 0;
  int messages = 0;

  final ApiClient _api = ApiClient();
  Timer? _timer;
  Future<void>? _inFlight;
  bool _started = false;
  String? _userId;

  /// Starts polling and lifecycle refresh (safe to call more than once).
  void start() {
    // Another account signed in on this phone: never show its numbers.
    if (_userId != Viewer.userId) {
      _userId = Viewer.userId;
      set(alerts: 0, messages: 0);
    }
    if (_started) {
      refresh();
      return;
    }
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(seconds: 60), (_) => refresh());
    refresh();
  }

  /// Stops polling and clears the numbers (sign-out).
  void stop() {
    _timer?.cancel();
    _timer = null;
    if (_started) WidgetsBinding.instance.removeObserver(this);
    _started = false;
    set(alerts: 0, messages: 0);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  void set({required int alerts, required int messages}) {
    final a = alerts < 0 ? 0 : alerts;
    final m = messages < 0 ? 0 : messages;
    if (a == this.alerts && m == this.messages) return;
    this.alerts = a;
    this.messages = m;
    notifyListeners();
  }

  Future<void> refresh() => _inFlight ??= _fetch().whenComplete(() {
    _inFlight = null;
  });

  Future<void> _fetch() async {
    try {
      final token = (await SessionService.getIdToken())?.trim() ?? '';
      if (token.isEmpty) return;
      final r = await _api.get(
        '${ApiEndpoints.notifications}/badges',
        accessToken: token,
      );
      set(
        alerts: (r['alerts'] as num?)?.toInt() ?? 0,
        messages: (r['messages'] as num?)?.toInt() ?? 0,
      );
    } catch (_) {
      // Keep the last known numbers; the next refresh tries again.
    }
  }
}

/// "99+" above 99; null (hidden) at 0.
String? badgeLabel(int count) {
  if (count <= 0) return null;
  return count > 99 ? '99+' : '$count';
}

/// Small red count bubble on the top-right corner of [child].
class CountBadge extends StatelessWidget {
  const CountBadge({required this.count, required this.child, super.key});

  final int count;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final label = badgeLabel(count);
    return Badge(
      isLabelVisible: label != null,
      label: Text(
        label ?? '',
        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800),
      ),
      backgroundColor: const Color(0xFFD93025),
      textColor: Colors.white,
      offset: const Offset(4, -4),
      child: child,
    );
  }
}

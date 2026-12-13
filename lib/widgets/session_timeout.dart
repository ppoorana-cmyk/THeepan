import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart' show StateProvider;
import 'package:flutter/services.dart' show HardwareKeyboard, KeyEvent;
import 'package:material_ui/material_ui.dart';

import '../providers.dart';

/// Signs the user out after a period without taps, scrolls or key presses,
/// and when the app comes back after being away that long (SRS 6: session
/// expiration). Null disables it.
final sessionTimeoutProvider = Provider<Duration?>(
  (ref) => const Duration(minutes: 15),
);

/// Set when the last sign-out was caused by the timeout, so the sign-in
/// screen can say why.
final signedOutForInactivityProvider = StateProvider<bool>((ref) => false);

class SessionTimeout extends ConsumerStatefulWidget {
  const SessionTimeout({super.key, required this.child});
  final Widget child;
  @override
  ConsumerState<SessionTimeout> createState() => _SessionTimeoutState();
}

class _SessionTimeoutState extends ConsumerState<SessionTimeout>
    with WidgetsBindingObserver {
  Timer? _timer;
  DateTime _last = DateTime.now();

  Duration? get _limit => ref.read(sessionTimeoutProvider);
  bool get _signedIn => ref.read(authStateProvider).value != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    _timer?.cancel();
    HardwareKeyboard.instance.removeHandler(_onKey);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  bool _onKey(KeyEvent _) {
    _activity();
    return false;
  }

  void _activity() {
    _last = DateTime.now();
    _restart();
  }

  void _restart() {
    _timer?.cancel();
    final limit = _limit;
    if (limit == null || !_signedIn) return;
    _timer = Timer(limit, _expire);
  }

  Future<void> _expire() async {
    _timer?.cancel();
    if (!_signedIn) return;
    ref.read(signedOutForInactivityProvider.notifier).state = true;
    final uid = ref.read(authStateProvider).value?.uid;
    if (uid != null) {
      try {
        await ref
            .read(activityRepositoryProvider)
            .recordAccount(uid, 'account.session_expired');
      } catch (_) {}
    }
    await ref.read(authServiceProvider).signOut();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final limit = _limit;
    if (limit != null &&
        _signedIn &&
        DateTime.now().difference(_last) >= limit) {
      _expire();
    } else {
      _restart();
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(authStateProvider, (prev, next) {
      if (next.value != null) {
        _activity();
      } else {
        _timer?.cancel();
      }
    });
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _activity(),
      onPointerSignal: (_) => _activity(),
      child: widget.child,
    );
  }
}

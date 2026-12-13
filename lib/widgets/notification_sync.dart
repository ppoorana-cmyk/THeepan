import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../providers.dart';
import '../router.dart';
import '../services/local_notification_service.dart';

/// Keeps phone notifications in step with the user's reminders and
/// appointments, and clears them on sign-out so a shared phone doesn't keep
/// showing someone's reminders.
class NotificationSync extends ConsumerStatefulWidget {
  const NotificationSync({super.key, required this.child});
  final Widget child;
  @override
  ConsumerState<NotificationSync> createState() => _NotificationSyncState();
}

class _NotificationSyncState extends ConsumerState<NotificationSync>
    with WidgetsBindingObserver {
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final service = ref.read(notificationServiceProvider);
    if (service is LocalNotificationService) {
      service.onOpen = (route) => ref.read(routerProvider).push(route);
      service.start();
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The schedule covers the next week; refresh it whenever the app opens.
    if (state == AppLifecycleState.resumed) _schedule();
  }

  void _schedule() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), _sync);
  }

  Future<void> _sync() async {
    final service = ref.read(notificationServiceProvider);
    try {
      if (ref.read(authStateProvider).value == null) {
        await service.clear();
        return;
      }
      final meds = ref.read(medicationsProvider);
      final rems = ref.read(remindersProvider);
      final apps = ref.read(appointmentsProvider);
      // Wait until everything has loaded, so a half-loaded list never wipes
      // reminders.
      if (!meds.hasValue || !rems.hasValue || !apps.hasValue) return;
      await service.sync(
        medications: meds.value!,
        schedules: rems.value!,
        appointments: apps.value!,
      );
    } catch (_) {
      // Notifications are best effort; the Today screen always works.
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(authStateProvider, (_, _) => _schedule());
    ref.listen(medicationsProvider, (_, _) => _schedule());
    ref.listen(remindersProvider, (_, _) => _schedule());
    ref.listen(appointmentsProvider, (_, _) => _schedule());
    return widget.child;
  }
}

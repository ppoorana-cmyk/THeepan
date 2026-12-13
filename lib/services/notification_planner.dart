import 'package:intl/intl.dart';

import '../models/appointment.dart';
import '../models/medication.dart';

/// One phone notification to schedule.
class PlannedNotification {
  const PlannedNotification({
    required this.id,
    required this.at,
    required this.title,
    required this.body,
    required this.route,
  });

  /// Stable within one plan; the whole set is replaced on each sync.
  final int id;

  /// Local wall-clock time.
  final DateTime at;
  final String title;
  final String body;

  /// Screen to open when the notification is tapped.
  final String route;
}

/// iOS keeps at most 64 pending notifications per app; stay under it.
const maxPendingNotifications = 60;

/// How far ahead medication reminders are scheduled. The app re-plans each
/// time it opens or a reminder changes, so this rolls forward.
const notificationWindow = Duration(days: 7);

/// Works out which notifications should be pending at [now].
///
/// Text is deliberately general: notifications can show on a locked screen,
/// so they never name a medication, dose, provider or reason (SRS 6).
List<PlannedNotification> planNotifications({
  required DateTime now,
  required List<Medication> medications,
  required List<ReminderSchedule> schedules,
  required List<Appointment> appointments,
  String Function(DateTime)? formatTime,
}) {
  final time = formatTime ?? DateFormat.jm().format;
  final out = <PlannedNotification>[];

  // Medication doses: group doses at the same minute into one notification.
  final byMinute = <DateTime, int>{};
  final today = DateTime(now.year, now.month, now.day);
  for (var i = 0; i <= notificationWindow.inDays; i++) {
    final day = DateTime(today.year, today.month, today.day + i);
    for (final d in dosesOn(day, medications, schedules, const {})) {
      final at = DateTime(
        day.year,
        day.month,
        day.day,
        d.time.hour,
        d.time.minute,
      );
      if (!at.isAfter(now)) continue;
      byMinute.update(at, (n) => n + 1, ifAbsent: () => 1);
    }
  }
  for (final e in byMinute.entries) {
    out.add(
      PlannedNotification(
        id: 0,
        at: e.key,
        title: 'Medication reminder',
        body: e.value == 1
            ? 'You have a dose scheduled at ${time(e.key)}. Open the app to '
                  'record it.'
            : 'You have ${e.value} doses scheduled at ${time(e.key)}. Open '
                  'the app to record them.',
        route: '/today',
      ),
    );
  }

  // Appointments: one notification at each appointment's reminder time.
  for (final a in appointments) {
    final remind = a.remindAt?.toLocal();
    if (remind == null || !a.isUpcoming(now.toUtc())) continue;
    if (!remind.isAfter(now)) continue;
    final starts = a.startsAt.toLocal();
    final sameDay =
        starts.year == remind.year &&
        starts.month == remind.month &&
        starts.day == remind.day;
    out.add(
      PlannedNotification(
        id: 0,
        at: remind,
        title: 'Appointment reminder',
        body: sameDay
            ? 'You have an appointment today at ${time(starts)}.'
            : 'You have an appointment on '
                  '${DateFormat.MMMEd().format(starts)} at ${time(starts)}.',
        route: '/appointments/${a.id}/edit',
      ),
    );
  }

  out.sort((a, b) => a.at.compareTo(b.at));
  final kept = out.take(maxPendingNotifications).toList();
  return [
    for (var i = 0; i < kept.length; i++)
      PlannedNotification(
        id: i + 1,
        at: kept[i].at,
        title: kept[i].title,
        body: kept[i].body,
        route: kept[i].route,
      ),
  ];
}

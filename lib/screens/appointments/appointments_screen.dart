import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/appointment.dart';
import '../../providers.dart';

/// Upcoming and past appointments (SRS 3.7).
class AppointmentsScreen extends ConsumerWidget {
  const AppointmentsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(appointmentsProvider);
    final all = async.value ?? const <Appointment>[];
    final now = DateTime.now();
    final upcoming = [
      for (final a in all)
        if (a.isUpcoming(now)) a,
    ];
    final past = [
      for (final a in all.reversed)
        if (!a.isUpcoming(now)) a,
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Appointments')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/appointments/new'),
        icon: const Icon(Icons.add),
        label: const Text('Add appointment'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: async.isLoading && all.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : all.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: Text(
                      'No appointments yet. Tap "Add appointment" to '
                      'record one and set a reminder.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 88),
                  children: [
                    const AppointmentReminderBanner(),
                    _Header('Upcoming'),
                    if (upcoming.isEmpty)
                      const ListTile(title: Text('Nothing scheduled.')),
                    for (final a in upcoming) AppointmentTile(a),
                    if (past.isNotEmpty) ...[
                      _Header('Past and cancelled'),
                      for (final a in past) AppointmentTile(a),
                    ],
                  ],
                ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(8, 16, 8, 4),
    child: Semantics(
      header: true,
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
    ),
  );
}

class AppointmentTile extends StatelessWidget {
  const AppointmentTile(this.a, {super.key});
  final Appointment a;
  @override
  Widget build(BuildContext context) {
    final when = DateFormat.yMMMEd().add_jm().format(a.startsAt.toLocal());
    return ListTile(
      leading: Icon(switch (a.status) {
        AppointmentStatus.scheduled => Icons.event,
        AppointmentStatus.completed => Icons.event_available,
        AppointmentStatus.cancelled => Icons.event_busy,
      }),
      title: Text(a.title.isEmpty ? a.provider : a.title),
      subtitle: Text(
        [
          when,
          if (a.title.isNotEmpty && a.provider.isNotEmpty) a.provider,
          if (a.location.isNotEmpty) a.location,
          if (a.status != AppointmentStatus.scheduled) a.status.label,
          if (a.status == AppointmentStatus.scheduled)
            reminderLabel(a.reminderMinutes),
        ].join(' · '),
      ),
      onTap: () => context.push('/appointments/${a.id}/edit'),
    );
  }
}

/// In-app reminder for appointments whose reminder time has arrived. Device
/// notifications are a later step; this shows on Home and Today.
class AppointmentReminderBanner extends ConsumerWidget {
  const AppointmentReminderBanner({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final due = [
      for (final a in ref.watch(appointmentsProvider).value ?? const [])
        if (a.reminderDue(now)) a,
    ];
    if (due.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final fmt = DateFormat.MMMEd().add_jm();
    return Card(
      color: scheme.secondaryContainer,
      child: Column(
        children: [
          for (final a in due)
            ListTile(
              leading: const Icon(Icons.notifications_active_outlined),
              title: Text(
                'Coming up: ${a.title.isEmpty ? a.provider : a.title}',
              ),
              subtitle: Text(
                [
                  fmt.format(a.startsAt.toLocal()),
                  if (a.location.isNotEmpty) a.location,
                ].join(' · '),
              ),
              onTap: () => context.push('/appointments/${a.id}/edit'),
            ),
        ],
      ),
    );
  }
}

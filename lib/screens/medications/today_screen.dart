import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/medication.dart';
import '../../providers.dart';
import '../../widgets/form_helpers.dart';
import '../appointments/appointments_screen.dart';
import 'reminder_notice.dart';

/// Today's scheduled doses. The user marks each as taken or skipped; anything
/// else stays "not recorded" (SRS 3.5).
class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key});
  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen> {
  DateTime _day = DateUtils.dateOnly(DateTime.now());

  @override
  Widget build(BuildContext context) {
    final key = DateTime.utc(_day.year, _day.month, _day.day);
    final meds = ref.watch(medicationsProvider).value ?? const <Medication>[];
    final schedules = ref.watch(remindersProvider).value ?? const [];
    final logs = ref.watch(doseLogsProvider(key)).value ?? const {};
    final doses = dosesOn(_day, meds, schedules, logs);
    final uid = ref.watch(authStateProvider).value?.uid ?? '';
    final isToday = DateUtils.isSameDay(_day, DateTime.now());
    final time = DateFormat.jm();
    final recorded = doses.where((d) => d.log != null).length;

    Future<void> record(ScheduledDose d, DoseStatus? s) async {
      try {
        await ref.read(medicationRepositoryProvider).recordDose(uid, d, s);
      } catch (_) {
        if (context.mounted) showError(context, 'Could not save. Try again.');
      }
    }

    return Scaffold(
      appBar: AppBar(title: const Text("Today's reminders")),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const AppointmentReminderBanner(),
              Row(
                children: [
                  IconButton(
                    tooltip: 'Previous day',
                    icon: const Icon(Icons.chevron_left),
                    onPressed: () => setState(
                      () => _day = DateUtils.addDaysToDate(_day, -1),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      isToday
                          ? 'Today, ${DateFormat.MMMMd().format(_day)}'
                          : DateFormat.yMMMMEEEEd().format(_day),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Next day',
                    icon: const Icon(Icons.chevron_right),
                    onPressed: isToday
                        ? null
                        : () => setState(
                            () => _day = DateUtils.addDaysToDate(_day, 1),
                          ),
                  ),
                ],
              ),
              const ReminderNotice(),
              const SizedBox(height: 8),
              if (doses.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      const Text(
                        'No reminders scheduled for this day.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () => context.push('/medications'),
                        child: const Text('Go to my medications'),
                      ),
                    ],
                  ),
                )
              else ...[
                Text(
                  '$recorded of ${doses.length} recorded',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                for (final d in doses)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                time.format(
                                  DateTime(
                                    2000,
                                    1,
                                    1,
                                    d.time.hour,
                                    d.time.minute,
                                  ),
                                ),
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(width: 12),
                              Expanded(child: Text(d.medication.displayName)),
                            ],
                          ),
                          if (d.schedule.instructions.isNotEmpty)
                            Text(d.schedule.instructions),
                          const SizedBox(height: 8),
                          SegmentedButton<DoseStatus?>(
                            emptySelectionAllowed: true,
                            segments: const [
                              ButtonSegment(
                                value: DoseStatus.taken,
                                icon: Icon(Icons.check),
                                label: Text('Taken'),
                              ),
                              ButtonSegment(
                                value: DoseStatus.skipped,
                                icon: Icon(Icons.redo),
                                label: Text('Skipped'),
                              ),
                            ],
                            selected: {if (d.log != null) d.log!.status},
                            onSelectionChanged: (s) =>
                                record(d, s.isEmpty ? null : s.first),
                          ),
                          Text(
                            d.log == null
                                ? 'Not recorded'
                                : '${d.log!.status.label}, recorded '
                                      '${time.format(d.log!.recordedAt.toLocal())}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

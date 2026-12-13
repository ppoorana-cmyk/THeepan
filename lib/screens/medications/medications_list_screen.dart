import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/medication.dart';
import '../../providers.dart';

/// The user's medication list, grouped by status (SRS 3.4).
class MedicationsListScreen extends ConsumerWidget {
  const MedicationsListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(medicationsProvider);
    final meds = async.value ?? const <Medication>[];
    final reminders = ref.watch(remindersProvider).value ?? const [];
    final text = Theme.of(context).textTheme;

    Widget group(MedicationStatus status) {
      final list = meds.where((m) => m.status == status).toList();
      if (list.isEmpty) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text(
              '${status.label} (${list.length})',
              style: text.titleSmall,
            ),
          ),
          for (final m in list)
            Card(
              child: ListTile(
                leading: const Icon(Icons.medication_outlined),
                title: Text(m.displayName),
                subtitle: Text(
                  [
                    m.form.label,
                    if (m.instructions.isNotEmpty) m.instructions,
                  ].join(' · '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing:
                    reminders.any((r) => r.medicationId == m.id && !r.paused)
                    ? const Icon(Icons.alarm, semanticLabel: 'Has reminders')
                    : null,
                onTap: () => context.push('/medications/${m.id}'),
              ),
            ),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('My medications'),
        actions: [
          TextButton.icon(
            onPressed: () => context.push('/today'),
            icon: const Icon(Icons.today_outlined),
            label: const Text('Today'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/medications/new'),
        icon: const Icon(Icons.add),
        label: const Text('Add medication'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: async.isLoading && meds.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : meds.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: Text(
                      'No medications yet. Tap "Add medication" to keep '
                      'a list of what you take and set reminders.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 88),
                  children: [
                    group(MedicationStatus.current),
                    group(MedicationStatus.paused),
                    group(MedicationStatus.discontinued),
                  ],
                ),
        ),
      ),
    );
  }
}

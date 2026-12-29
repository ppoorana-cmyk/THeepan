import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/medication.dart';
import '../../providers.dart';
import '../../services/file_opener.dart';
import '../../widgets/form_helpers.dart';

class MedicationDetailScreen extends ConsumerWidget {
  const MedicationDetailScreen({super.key, required this.id});
  final String id;

  Future<bool> _confirm(
    BuildContext context,
    String title,
    String body,
  ) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
              onPressed: () => c.pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => c.pop(true),
              child: const Text('Delete'),
            ),
          ],
        ),
      ) ==
      true;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(medicationsProvider);
    final m = async.value?.where((x) => x.id == id).firstOrNull;
    if (m == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Medication')),
        body: Center(
          child: async.isLoading
              ? const CircularProgressIndicator()
              : const Text('This medication no longer exists.'),
        ),
      );
    }
    final uid = ref.watch(authStateProvider).value?.uid ?? '';
    final repo = ref.read(medicationRepositoryProvider);
    final reminders = (ref.watch(remindersProvider).value ?? const [])
        .where((r) => r.medicationId == id)
        .toList();
    final purchases = (ref.watch(purchasesProvider).value ?? const [])
        .where((p) => p.medicationId == id)
        .toList();
    final linked = m.documentId == null
        ? null
        : (ref.watch(documentsProvider).value ?? const [])
              .where((d) => d.id == m.documentId)
              .firstOrNull;
    final date = DateFormat.yMMMd();
    final time = DateFormat.jm();
    String t(DoseTime d) => time.format(DateTime(2000, 1, 1, d.hour, d.minute));
    final text = Theme.of(context).textTheme;

    Widget field(String label, String value) => value.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: text.labelLarge),
                SelectableText(value),
              ],
            ),
          );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Medication'),
        actions: [
          IconButton(
            tooltip: 'Edit',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => context.push('/medications/$id/edit'),
          ),
          IconButton(
            tooltip: 'Delete',
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              if (!await _confirm(
                context,
                'Delete ${m.name}?',
                'Its reminders, purchase records and dose history will '
                    'also be permanently deleted. To keep the history, '
                    'mark it as discontinued instead.',
              )) {
                return;
              }
              try {
                await repo.deleteMedication(uid, id);
                if (context.mounted) context.pop();
              } catch (_) {
                if (context.mounted) {
                  showError(context, 'Could not delete. Please try again.');
                }
              }
            },
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(m.displayName, style: text.headlineSmall),
              Text(m.form.label),
              const SizedBox(height: 12),
              SegmentedButton<MedicationStatus>(
                segments: [
                  for (final s in MedicationStatus.values)
                    ButtonSegment(value: s, label: Text(s.label)),
                ],
                selected: {m.status},
                onSelectionChanged: (s) => repo.saveMedication(
                  uid,
                  m.copyWith(
                    status: s.first,
                    updatedAt: DateTime.now().toUtc(),
                  ),
                  isNew: false,
                ),
              ),
              if (m.status != MedicationStatus.current)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'Reminders for this medication are not shown on the '
                    'Today screen while it is ${m.status.label.toLowerCase()}.',
                    style: text.bodySmall,
                  ),
                ),
              const SizedBox(height: 16),
              field('Instructions', m.instructions),
              field('Prescriber', m.prescriber),
              field(
                'Dates',
                m.endDate == null
                    ? 'Started ${date.format(m.startDate)}'
                    : '${date.format(m.startDate)} to '
                          '${date.format(m.endDate!)}',
              ),
              field('Notes', m.notes),
              if (linked != null)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.description_outlined),
                    title: Text(linked.title),
                    subtitle: const Text('From this prescription record'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/records/${linked.id}'),
                  ),
                ),
              const Divider(height: 32),
              Row(
                children: [
                  Expanded(child: Text('Reminders', style: text.titleMedium)),
                  TextButton.icon(
                    onPressed: () =>
                        context.push('/medications/$id/reminders/new'),
                    icon: const Icon(Icons.add_alarm),
                    label: const Text('Add'),
                  ),
                ],
              ),
              if (reminders.isEmpty)
                const Text('No reminders set.')
              else
                for (final r in reminders)
                  Card(
                    child: ListTile(
                      leading: Icon(
                        r.paused ? Icons.alarm_off : Icons.alarm_on_outlined,
                      ),
                      title: Text(([...r.times]..sort()).map(t).join(', ')),
                      subtitle: Text(
                        r.paused ? 'Paused' : r.summary(t, date.format),
                      ),
                      onTap: () =>
                          context.push('/medications/$id/reminders/${r.id}'),
                      trailing: Switch(
                        value: !r.paused,
                        onChanged: (on) => repo.saveReminder(
                          uid,
                          r.copyWith(
                            paused: !on,
                            updatedAt: DateTime.now().toUtc(),
                          ),
                          isNew: false,
                        ),
                      ),
                    ),
                  ),
              const Divider(height: 32),
              Row(
                children: [
                  Expanded(child: Text('Purchases', style: text.titleMedium)),
                  TextButton.icon(
                    onPressed: () =>
                        context.push('/medications/$id/purchases/new'),
                    icon: const Icon(Icons.add_shopping_cart),
                    label: const Text('Add'),
                  ),
                ],
              ),
              if (purchases.isEmpty)
                const Text('No purchases recorded.')
              else
                for (final p in purchases)
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.receipt_long_outlined),
                      title: Text(date.format(p.date)),
                      subtitle: Text(
                        [
                          if (p.pharmacy.isNotEmpty) p.pharmacy,
                          if (p.quantity.isNotEmpty) p.quantity,
                        ].join(' · '),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (p.receipt != null)
                            IconButton(
                              tooltip: 'Open receipt',
                              icon: const Icon(Icons.image_outlined),
                              onPressed: () async {
                                final a = p.receipt!;
                                try {
                                  await openAttachment(
                                    loadBytes: () => repo.receiptBytes(a),
                                    loadUrl: () => repo.receiptUrl(a),
                                    contentType: a.contentType,
                                  );
                                } catch (_) {
                                  if (context.mounted) {
                                    showError(
                                      context,
                                      'Could not open the receipt.',
                                    );
                                  }
                                }
                              },
                            ),
                          IconButton(
                            tooltip: 'Delete purchase',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () async {
                              if (await _confirm(
                                context,
                                'Delete this purchase?',
                                'The record and any receipt photo will be '
                                    'permanently deleted.',
                              )) {
                                await repo.deletePurchase(uid, p);
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
              const Divider(height: 32),
              Text(
                'This is your personal record. The app does not give advice '
                'about starting, stopping or changing a medication. For '
                'questions about this medication, ask your pharmacist or '
                'prescriber.',
                style: text.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/vision_prescription.dart';
import '../../providers.dart';
import '../../widgets/form_helpers.dart';
import 'rx_table.dart';

class VisionDetailScreen extends ConsumerWidget {
  const VisionDetailScreen({super.key, required this.id});
  final String id;

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete this prescription?'),
        content: const Text('It will be permanently deleted.'),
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
    );
    if (ok != true || !context.mounted) return;
    final user = ref.read(authStateProvider).value;
    if (user == null) return;
    try {
      await ref.read(visionRepositoryProvider).delete(user.uid, id);
      if (context.mounted) context.pop();
    } catch (_) {
      if (context.mounted) showError(context, 'Could not delete. Try again.');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(visionProvider);
    final rx = async.value?.where((r) => r.id == id).firstOrNull;
    if (rx == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Prescription')),
        body: Center(
          child: async.isLoading
              ? const CircularProgressIndicator()
              : const Text('This prescription no longer exists.'),
        ),
      );
    }
    final docs = ref.watch(documentsProvider).value ?? const [];
    final linked = docs.where((d) => d.id == rx.documentId).firstOrNull;
    final fmt = DateFormat.yMMMMd();
    final text = Theme.of(context).textTheme;
    final expired = rx.isExpired(DateTime.now());

    return Scaffold(
      appBar: AppBar(
        title: const Text('Prescription'),
        actions: [
          IconButton(
            tooltip: 'Edit',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => context.push('/vision/$id/edit'),
          ),
          IconButton(
            tooltip: 'Delete',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _delete(context, ref),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('${rx.type.label} prescription', style: text.headlineSmall),
              const SizedBox(height: 4),
              Text(
                [
                  fmt.format(rx.date),
                  if (rx.provider.isNotEmpty) rx.provider,
                ].join(' · '),
              ),
              if (rx.expirationDate != null) ...[
                const SizedBox(height: 4),
                Text(
                  '${expired ? 'Expired' : 'Expires'} '
                  '${fmt.format(rx.expirationDate!)}',
                  style: expired
                      ? TextStyle(color: Theme.of(context).colorScheme.error)
                      : null,
                ),
              ],
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: RxTable(rx: rx),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(
                    rx.source == ValueSource.extracted
                        ? Icons.warning_amber_outlined
                        : Icons.edit_note,
                    size: 18,
                  ),
                  const SizedBox(width: 6),
                  Expanded(child: Text(rx.source.label, style: text.bodySmall)),
                ],
              ),
              if (rx.notes.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text('Notes', style: text.labelLarge),
                SelectableText(rx.notes),
              ],
              if (linked != null) ...[
                const SizedBox(height: 16),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.description_outlined),
                    title: Text(linked.title),
                    subtitle: const Text('Linked record'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/records/${linked.id}'),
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

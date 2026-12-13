import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/vision_prescription.dart';
import '../../providers.dart';

/// Lists recorded differences between two prescriptions, without inferring
/// any cause or diagnosis (SRS 3.3, 5).
class VisionCompareScreen extends ConsumerWidget {
  const VisionCompareScreen({super.key, required this.a, required this.b});
  final String a;
  final String b;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(visionProvider).value ?? const [];
    final x = list.where((r) => r.id == a).firstOrNull;
    final y = list.where((r) => r.id == b).firstOrNull;
    if (x == null || y == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Compare')),
        body: const Center(child: Text('Choose two prescriptions to compare.')),
      );
    }
    final (earlier, later) = x.date.isAfter(y.date) ? (y, x) : (x, y);
    final diffs = compareRx(earlier, later);
    final fmt = DateFormat.yMMMd();
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Compare prescriptions')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                '${fmt.format(earlier.date)} → ${fmt.format(later.date)}',
                style: text.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                diffs.isEmpty
                    ? 'No differences in the recorded values.'
                    : '${diffs.length} recorded '
                          '${diffs.length == 1 ? 'value differs' : 'values differ'}.',
              ),
              const SizedBox(height: 16),
              if (diffs.isNotEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Table(
                      columnWidths: const {0: FlexColumnWidth(1.6)},
                      children: [
                        TableRow(
                          children: [
                            for (final h in [
                              '',
                              fmt.format(earlier.date),
                              fmt.format(later.date),
                              'Change',
                            ])
                              Padding(
                                padding: const EdgeInsets.all(4),
                                child: Text(h, style: text.labelLarge),
                              ),
                          ],
                        ),
                        for (final d in diffs)
                          TableRow(
                            children: [
                              for (final c in [
                                d.label,
                                d.earlier,
                                d.later,
                                d.change,
                              ])
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                    horizontal: 4,
                                  ),
                                  child: Text(c),
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              if ([
                earlier,
                later,
              ].any((r) => r.source == ValueSource.extracted)) ...[
                const SizedBox(height: 8),
                const Text(
                  'One of these prescriptions has values extracted '
                  'from a document that you have not reviewed yet.',
                ),
              ],
              const SizedBox(height: 16),
              Text(
                'This shows how the recorded numbers differ. It does not '
                'explain why they changed or what they mean for your eyes. '
                'Ask your optometrist or ophthalmologist about your results.',
                style: text.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

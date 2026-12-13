import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/vision_prescription.dart';
import '../../providers.dart';

/// Prescriptions in date order; pick two to compare (SRS 3.3, flow
/// "Review vision history").
class VisionHistoryScreen extends ConsumerStatefulWidget {
  const VisionHistoryScreen({super.key});
  @override
  ConsumerState<VisionHistoryScreen> createState() =>
      _VisionHistoryScreenState();
}

class _VisionHistoryScreenState extends ConsumerState<VisionHistoryScreen> {
  final _selected = <String>[];

  void _toggle(String id) {
    setState(() {
      if (_selected.remove(id)) return;
      if (_selected.length == 2) _selected.removeAt(0);
      _selected.add(id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(visionProvider);
    final list = async.value ?? const <VisionPrescription>[];
    final fmt = DateFormat.yMMMd();
    final today = DateTime.now();

    return Scaffold(
      appBar: AppBar(title: const Text('Vision history')),
      floatingActionButton: _selected.length == 2
          ? FloatingActionButton.extended(
              onPressed: () => context.push(
                '/vision/compare?a=${_selected[0]}&b=${_selected[1]}',
              ),
              icon: const Icon(Icons.compare_arrows),
              label: const Text('Compare'),
            )
          : FloatingActionButton.extended(
              onPressed: () => context.push('/vision/new'),
              icon: const Icon(Icons.add),
              label: const Text('Add prescription'),
            ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: async.isLoading && list.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : list.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: Text(
                      'No prescriptions yet. Tap "Add prescription" to '
                      'enter one from your glasses or contact lens '
                      'prescription.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 88),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                      child: Text(
                        list.length < 2
                            ? 'Newest first.'
                            : 'Newest first. Tick two prescriptions to '
                                  'compare them.',
                      ),
                    ),
                    for (final rx in list)
                      Card(
                        child: ListTile(
                          leading: list.length < 2
                              ? const Icon(Icons.visibility_outlined)
                              : Checkbox(
                                  value: _selected.contains(rx.id),
                                  onChanged: (_) => _toggle(rx.id),
                                  semanticLabel:
                                      'Select ${fmt.format(rx.date)} '
                                      'to compare',
                                ),
                          title: Text(
                            '${fmt.format(rx.date)} · ${rx.type.label}',
                          ),
                          subtitle: Text(
                            [
                              'R ${Rx.diopters(rx.right.sphere)}'
                                  ' L ${Rx.diopters(rx.left.sphere)}',
                              if (rx.provider.isNotEmpty) rx.provider,
                              if (rx.isExpired(today)) 'Expired',
                            ].join(' · '),
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => context.push('/vision/${rx.id}'),
                        ),
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/measurement.dart';
import '../../providers.dart';
import '../../widgets/trend_chart.dart';

/// Measurements list and trend chart (SRS 3.6).
class MeasurementsScreen extends ConsumerStatefulWidget {
  const MeasurementsScreen({super.key, this.initialType});
  final MeasurementType? initialType;
  @override
  ConsumerState<MeasurementsScreen> createState() => _MeasurementsScreenState();
}

class _MeasurementsScreenState extends ConsumerState<MeasurementsScreen> {
  late MeasurementType _type = widget.initialType ?? MeasurementType.weight;
  MeasurementUnit? _unit;
  ChartPeriod _period = ChartPeriod.quarter;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(measurementsProvider);
    final all = async.value ?? const <Measurement>[];
    final ofType = [
      for (final m in all)
        if (m.type == _type) m,
    ];
    // Show the chart in the unit of the latest reading unless one was chosen.
    final unit =
        _unit ?? (ofType.isEmpty ? _type.units.first : ofType.first.unitInfo);
    final series = buildSeries(all, _type, unit, _period, DateTime.now());
    final fmt = DateFormat.yMMMd().add_jm();

    return Scaffold(
      appBar: AppBar(title: const Text('Measurements')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/measurements/new?type=${_type.name}'),
        icon: const Icon(Icons.add),
        label: Text('Add ${_type.label.toLowerCase()}'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final t in MeasurementType.values)
                    ChoiceChip(
                      label: Text(t.label),
                      selected: t == _type,
                      onSelected: (_) => setState(() {
                        _type = t;
                        _unit = null;
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (final p in ChartPeriod.values)
                    ChoiceChip(
                      label: Text(p.label),
                      selected: p == _period,
                      onSelected: (_) => setState(() => _period = p),
                    ),
                  if (_type.units.length > 1)
                    SegmentedButton<String>(
                      segments: [
                        for (final u in _type.units)
                          ButtonSegment(value: u.symbol, label: Text(u.symbol)),
                      ],
                      selected: {unit.symbol},
                      showSelectedIcon: false,
                      onSelectionChanged: (s) =>
                          setState(() => _unit = _type.unit(s.first)),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: TrendChart(series: series, title: _type.label),
                ),
              ),
              if (_type.hasTwoValues && series.points.isNotEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: Text('Upper line: systolic. Lower line: diastolic.'),
                ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'This chart shows the readings you recorded. It is not a '
                  'diagnosis. Talk to a healthcare professional about what '
                  'your readings mean for you.',
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'All ${_type.label.toLowerCase()} readings',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (async.isLoading && all.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (ofType.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Text('No readings yet.'),
                )
              else
                for (final m in ofType)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(m.display),
                    subtitle: Text(
                      [
                        fmt.format(m.takenAt.toLocal()),
                        m.source.label,
                        if (m.sourceDetail.isNotEmpty) m.sourceDetail,
                        if (m.note.isNotEmpty) m.note,
                      ].join(' · '),
                    ),
                    trailing: m.source == MeasurementSource.imported
                        ? const Icon(
                            Icons.download_done,
                            semanticLabel: 'Imported',
                          )
                        : null,
                    onTap: () => context.push('/measurements/${m.id}/edit'),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

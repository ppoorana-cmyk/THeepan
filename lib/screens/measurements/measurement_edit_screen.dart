import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/measurement.dart';
import '../../models/user_profile.dart';
import '../../providers.dart';
import '../../widgets/form_helpers.dart';

/// Add or edit one reading (SRS 3.6: value, unit, date/time, note, source).
class MeasurementEditScreen extends ConsumerStatefulWidget {
  const MeasurementEditScreen({super.key, this.id, this.type});
  final String? id;
  final MeasurementType? type;
  @override
  ConsumerState<MeasurementEditScreen> createState() =>
      _MeasurementEditScreenState();
}

class _MeasurementEditScreenState extends ConsumerState<MeasurementEditScreen> {
  final _form = GlobalKey<FormState>();
  final _value = TextEditingController();
  final _value2 = TextEditingController();
  final _detail = TextEditingController();
  final _note = TextEditingController();
  late MeasurementType _type = widget.type ?? MeasurementType.weight;
  late MeasurementUnit _unit = _type.units.first;
  DateTime _at = DateTime.now();
  Measurement? _existing;
  bool _busy = false;

  bool get _isNew => widget.id == null;

  /// New readings start in the units chosen in the profile.
  MeasurementUnit _defaultUnit(MeasurementType t) {
    final imperial =
        ref.read(profileProvider).value?.unitSystem == UnitSystem.imperial;
    return imperial && t.units.length > 1 ? t.units[1] : t.units.first;
  }

  @override
  void initState() {
    super.initState();
    if (_isNew) _unit = _defaultUnit(_type);
  }

  @override
  void dispose() {
    for (final c in [_value, _value2, _detail, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  void _load(Measurement m) {
    if (_existing != null) return;
    _existing = m;
    _type = m.type;
    _unit = m.unitInfo;
    _value.text = _unit.format(m.value);
    _value2.text = m.value2 == null ? '' : _unit.format(m.value2!);
    _detail.text = m.sourceDetail;
    _note.text = m.note;
    _at = m.takenAt.toLocal();
  }

  Future<void> _pickWhen() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _at,
      firstDate: DateTime(1950),
      lastDate: DateTime.now(),
      helpText: 'Date of reading',
    );
    if (d == null || !mounted) return;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_at),
      helpText: 'Time of reading',
    );
    setState(() {
      _at = DateTime(
        d.year,
        d.month,
        d.day,
        t?.hour ?? _at.hour,
        t?.minute ?? _at.minute,
      );
    });
  }

  double _num(String s) => double.parse(s.trim().replaceAll(',', '.'));

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final user = ref.read(authStateProvider).value;
    if (user == null) return;
    final repo = ref.read(measurementRepositoryProvider);
    final now = DateTime.now().toUtc();
    final m = Measurement(
      id: _existing?.id ?? repo.newId(user.uid),
      type: _type,
      value: _num(_value.text),
      value2: _type.hasTwoValues ? _num(_value2.text) : null,
      unit: _unit.symbol,
      takenAt: _at.toUtc(),
      source: _existing?.source ?? MeasurementSource.entered,
      sourceDetail: _detail.text.trim(),
      note: _note.text.trim(),
      createdAt: _existing?.createdAt ?? now,
      updatedAt: now,
    );
    setState(() => _busy = true);
    try {
      await repo.save(user.uid, m, isNew: _isNew);
      if (mounted) context.pop();
    } catch (_) {
      if (mounted) showError(context, 'Could not save. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete this reading?'),
        content: const Text('This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final user = ref.read(authStateProvider).value;
    if (user == null) return;
    await ref.read(measurementRepositoryProvider).delete(user.uid, widget.id!);
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    if (!_isNew) {
      final all = ref.watch(measurementsProvider).value;
      final m = all?.where((m) => m.id == widget.id).firstOrNull;
      if (m == null) {
        return Scaffold(
          appBar: AppBar(title: const Text('Reading')),
          body: Center(
            child: all == null
                ? const CircularProgressIndicator()
                : const Text('This reading was not found.'),
          ),
        );
      }
      _load(m);
    }
    final twoValues = _type.hasTwoValues;
    return Scaffold(
      appBar: AppBar(
        title: Text(_isNew ? 'Add reading' : 'Edit reading'),
        actions: [
          if (!_isNew)
            IconButton(
              tooltip: 'Delete reading',
              icon: const Icon(Icons.delete_outline),
              onPressed: _busy ? null : _delete,
            ),
        ],
      ),
      body: Form(
        key: _form,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                DropdownButtonFormField<MeasurementType>(
                  initialValue: _type,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Type'),
                  items: [
                    for (final t in MeasurementType.values)
                      DropdownMenuItem(value: t, child: Text(t.label)),
                  ],
                  onChanged: _isNew
                      ? (t) => setState(() {
                          _type = t!;
                          _unit = _defaultUnit(t);
                        })
                      : null,
                ),
                const SizedBox(height: 12),
                if (_type.units.length > 1) ...[
                  SegmentedButton<String>(
                    segments: [
                      for (final u in _type.units)
                        ButtonSegment(value: u.symbol, label: Text(u.symbol)),
                    ],
                    selected: {_unit.symbol},
                    showSelectedIcon: false,
                    onSelectionChanged: (s) =>
                        setState(() => _unit = _type.unit(s.first)),
                  ),
                  const SizedBox(height: 12),
                ],
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _value,
                        decoration: InputDecoration(
                          labelText: twoValues ? 'Systolic (top)' : 'Value',
                          suffixText: _unit.symbol,
                        ),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        validator: (v) => checkMeasurementValue(
                          _type,
                          _unit,
                          v ?? '',
                          label: twoValues ? 'the systolic value' : 'a value',
                        ),
                      ),
                    ),
                    if (twoValues) ...[
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _value2,
                          decoration: InputDecoration(
                            labelText: 'Diastolic (bottom)',
                            suffixText: _unit.symbol,
                          ),
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          validator: (v) => checkMeasurementValue(
                            _type,
                            _unit,
                            v ?? '',
                            label: 'the diastolic value',
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.event),
                  title: const Text('Date and time'),
                  subtitle: Text(DateFormat.yMMMd().add_jm().format(_at)),
                  onTap: _pickWhen,
                ),
                TextFormField(
                  controller: _detail,
                  decoration: const InputDecoration(
                    labelText: 'Source (optional)',
                    hintText: 'e.g. Home monitor, clinic visit',
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _note,
                  decoration: const InputDecoration(
                    labelText: 'Note (optional)',
                  ),
                  maxLines: 3,
                ),
                if (_existing?.source == MeasurementSource.imported)
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Text('This reading was imported.'),
                  ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _busy ? null : _save,
                  child: Text(_busy ? 'Saving…' : 'Save'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

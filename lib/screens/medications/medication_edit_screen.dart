import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/health_document.dart';
import '../../models/medication.dart';
import '../../providers.dart';
import '../../widgets/form_helpers.dart';

class MedicationEditScreen extends ConsumerStatefulWidget {
  const MedicationEditScreen({super.key, this.id, this.fromDocument});
  final String? id;

  /// For a new medication: the uploaded prescription record it comes from.
  final String? fromDocument;
  @override
  ConsumerState<MedicationEditScreen> createState() =>
      _MedicationEditScreenState();
}

class _MedicationEditScreenState extends ConsumerState<MedicationEditScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _strength = TextEditingController();
  final _instructions = TextEditingController();
  final _prescriber = TextEditingController();
  final _notes = TextEditingController();
  MedicationForm _formType = MedicationForm.tablet;
  MedicationStatus _status = MedicationStatus.current;
  DateTime _start = DateTime.now();
  DateTime? _end;
  Medication? _existing;
  String? _documentId;
  bool _prefilled = false;
  bool _busy = false;

  bool get _isNew => widget.id == null;

  @override
  void dispose() {
    for (final c in [_name, _strength, _instructions, _prescriber, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  void _load(Medication m) {
    if (_existing != null) return;
    _existing = m;
    _name.text = m.name;
    _strength.text = m.strength;
    _instructions.text = m.instructions;
    _prescriber.text = m.prescriber;
    _notes.text = m.notes;
    _formType = m.form;
    _status = m.status;
    _start = localCalendarDay(m.startDate);
    _end = (m.endDate == null ? null : localCalendarDay(m.endDate!));
    _documentId = m.documentId;
  }

  /// Starts a new medication from a prescription record: links it and copies
  /// the date and prescriber. Name, strength and directions are entered by
  /// the user from the prescription.
  void _prefill(HealthDocument d) {
    if (_prefilled) return;
    _prefilled = true;
    _documentId = d.id;
    _start = localCalendarDay(d.recordDate);
    _prescriber.text = d.provider;
  }

  DateTime _day(DateTime d) => DateTime.utc(d.year, d.month, d.day);

  Future<void> _pick({required bool end}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: end ? (_end ?? _start) : _start,
      firstDate: end ? _start : DateTime(1950),
      lastDate: DateTime(DateTime.now().year + 5),
      helpText: end ? 'End date' : 'Start date',
    );
    if (picked != null) setState(() => end ? _end = picked : _start = picked);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_end != null && _day(_end!).isBefore(_day(_start))) {
      showError(context, 'The end date is before the start date.');
      return;
    }
    final user = ref.read(authStateProvider).value;
    if (user == null) return;
    final repo = ref.read(medicationRepositoryProvider);
    final now = DateTime.now().toUtc();
    final m = Medication(
      id: _existing?.id ?? repo.newId(user.uid),
      name: _name.text.trim(),
      strength: _strength.text.trim(),
      form: _formType,
      instructions: _instructions.text.trim(),
      startDate: _day(_start),
      endDate: _end == null ? null : _day(_end!),
      prescriber: _prescriber.text.trim(),
      status: _status,
      notes: _notes.text.trim(),
      documentId: _documentId,
      createdAt: _existing?.createdAt ?? now,
      updatedAt: now,
    );
    setState(() => _busy = true);
    try {
      await repo.saveMedication(user.uid, m, isNew: _isNew);
      if (!mounted) return;
      _isNew ? context.pushReplacement('/medications/${m.id}') : context.pop();
    } catch (_) {
      if (mounted) showError(context, 'Could not save. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_isNew) {
      final async = ref.watch(medicationsProvider);
      final m = async.value?.where((x) => x.id == widget.id).firstOrNull;
      if (m == null) {
        return Scaffold(
          appBar: AppBar(title: const Text('Edit medication')),
          body: Center(
            child: async.isLoading
                ? const CircularProgressIndicator()
                : const Text('This medication no longer exists.'),
          ),
        );
      }
      _load(m);
    }
    final allDocs =
        ref.watch(documentsProvider).value ?? const <HealthDocument>[];
    if (_isNew && widget.fromDocument != null) {
      final from = allDocs.where((d) => d.id == widget.fromDocument);
      if (from.isNotEmpty) _prefill(from.first);
    }
    final docs = allDocs
        .where(
          (d) =>
              d.category == DocumentCategory.prescription ||
              d.id == _documentId,
        )
        .toList();
    final fmt = DateFormat.yMMMMd();
    return NarrowPage(
      title: _isNew ? 'Add medication' : 'Edit medication',
      children: [
        Form(
          key: _form,
          child: Column(
            children: [
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(
                  labelText: 'Name',
                  hintText: 'As on the label',
                ),
                textCapitalization: TextCapitalization.words,
                validator: (v) => requiredField(v, 'medication name'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _strength,
                decoration: const InputDecoration(
                  labelText: 'Strength (optional)',
                  hintText: 'e.g. 500 mg or 5 mg/mL',
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<MedicationForm>(
                isExpanded: true,
                initialValue: _formType,
                decoration: const InputDecoration(labelText: 'Form'),
                items: [
                  for (final f in MedicationForm.values)
                    DropdownMenuItem(value: f, child: Text(f.label)),
                ],
                onChanged: (v) => setState(() => _formType = v ?? _formType),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _instructions,
                decoration: const InputDecoration(
                  labelText: 'Instructions (optional)',
                  hintText:
                      'As given by your prescriber or pharmacist, '
                      'e.g. 1 tablet twice daily with food',
                ),
                minLines: 1,
                maxLines: 3,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _prescriber,
                decoration: const InputDecoration(
                  labelText: 'Prescriber (optional)',
                ),
              ),
            ],
          ),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Start date'),
          subtitle: Text(fmt.format(_start)),
          trailing: const Icon(Icons.edit_calendar_outlined),
          onTap: () => _pick(end: false),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('End date (optional)'),
          subtitle: Text(_end == null ? 'Not set' : fmt.format(_end!)),
          trailing: _end == null
              ? const Icon(Icons.edit_calendar_outlined)
              : IconButton(
                  tooltip: 'Clear end date',
                  icon: const Icon(Icons.clear),
                  onPressed: () => setState(() => _end = null),
                ),
          onTap: () => _pick(end: true),
        ),
        const SizedBox(height: 8),
        Text('Status', style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 4),
        SegmentedButton<MedicationStatus>(
          segments: [
            for (final s in MedicationStatus.values)
              ButtonSegment(value: s, label: Text(s.label)),
          ],
          selected: {_status},
          onSelectionChanged: (s) => setState(() => _status = s.first),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _notes,
          decoration: const InputDecoration(labelText: 'Notes (optional)'),
          minLines: 2,
          maxLines: 4,
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String?>(
          // Rebuild once a record has been copied in, since initialValue is
          // only read when the field is created.
          key: ValueKey('linked-$_prefilled-${_existing?.id}'),
          isExpanded: true,
          initialValue: _documentId,
          decoration: const InputDecoration(
            labelText: 'Link to an uploaded record (optional)',
            helperText: 'Shows records with the type "Prescription"',
          ),
          items: [
            const DropdownMenuItem(value: null, child: Text('None')),
            for (final d in docs)
              DropdownMenuItem(
                value: d.id,
                child: Text(
                  '${d.title} (${DateFormat.yMMMd().format(d.recordDate)})',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (v) => setState(() => _documentId = v),
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: const Text('Save medication'),
        ),
      ],
    );
  }
}

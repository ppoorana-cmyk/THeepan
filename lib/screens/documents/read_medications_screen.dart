import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/health_document.dart';
import '../../models/medication.dart';
import '../../providers.dart';
import '../../services/prescription_parser.dart';
import '../../widgets/form_helpers.dart';

/// Reads a prescription record's file on the device and proposes the
/// medications on it. The user reviews, edits and picks what to add; nothing
/// is saved until they confirm.
class ReadMedicationsScreen extends ConsumerStatefulWidget {
  const ReadMedicationsScreen({
    super.key,
    required this.documentId,
    this.afterSave = false,
  });
  final String documentId;

  /// Opened straight after the record was saved, so leaving shows the record.
  final bool afterSave;

  @override
  ConsumerState<ReadMedicationsScreen> createState() =>
      _ReadMedicationsScreenState();
}

class _Row {
  _Row(MedicationCandidate c, {required this.selected, this.duplicate = false})
    : name = TextEditingController(text: c.name),
      strength = TextEditingController(text: c.strength),
      instructions = TextEditingController(text: c.instructions),
      supply = TextEditingController(text: c.supplyNote),
      form = c.form;

  final TextEditingController name, strength, instructions, supply;
  MedicationForm form;
  bool selected;
  final bool duplicate;

  void dispose() {
    for (final c in [name, strength, instructions, supply]) {
      c.dispose();
    }
  }
}

enum _Stage { reading, ready, unreadable, failed }

class _ReadMedicationsScreenState extends ConsumerState<ReadMedicationsScreen> {
  _Stage _stage = _Stage.reading;
  final _prescriber = TextEditingController();
  DateTime _start = DateTime.now();
  final _rows = <_Row>[];
  HealthDocument? _doc;
  bool _started = false;
  bool _busy = false;

  @override
  void dispose() {
    _prescriber.dispose();
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  Future<void> _read(HealthDocument doc) async {
    _started = true;
    _doc = doc;
    _prescriber.text = doc.provider;
    _start = localCalendarDay(doc.recordDate);
    final reader = ref.read(documentTextReaderProvider);
    final a = doc.attachment;
    if (a == null || !reader.canRead(a.contentType)) {
      setState(() => _stage = _Stage.unreadable);
      return;
    }
    try {
      final bytes = await ref.read(documentRepositoryProvider).downloadBytes(a);
      final text = bytes == null
          ? null
          : await reader.readText(bytes, a.contentType);
      if (!mounted) return;
      final parsed = parsePrescription(text ?? '');
      final existing = ref.read(medicationsProvider).value ?? const [];
      bool isDuplicate(MedicationCandidate c) => existing.any(
        (m) =>
            m.status == MedicationStatus.current &&
            m.name.toLowerCase() == c.name.toLowerCase() &&
            m.strength.toLowerCase() == c.strength.toLowerCase(),
      );
      setState(() {
        if (parsed.prescriber.isNotEmpty) _prescriber.text = parsed.prescriber;
        if (parsed.date != null) _start = localCalendarDay(parsed.date!);
        for (final c in parsed.medications) {
          final dup = isDuplicate(c);
          _rows.add(_Row(c, selected: !dup, duplicate: dup));
        }
        _stage = _Stage.ready;
      });
    } catch (_) {
      if (mounted) setState(() => _stage = _Stage.failed);
    }
  }

  Future<void> _pickStart() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _start,
      firstDate: DateTime(1950),
      lastDate: DateTime(DateTime.now().year + 5),
      helpText: 'Start date',
    );
    if (picked != null) setState(() => _start = picked);
  }

  Future<void> _add() async {
    final chosen = _rows.where((r) => r.selected).toList();
    if (chosen.any((r) => r.name.text.trim().isEmpty)) {
      showError(context, 'Each medication you add needs a name.');
      return;
    }
    final user = ref.read(authStateProvider).value;
    if (user == null || _doc == null) return;
    final repo = ref.read(medicationRepositoryProvider);
    final now = DateTime.now().toUtc();
    setState(() => _busy = true);
    try {
      for (final r in chosen) {
        final supply = r.supply.text.trim();
        await repo.saveMedication(
          user.uid,
          Medication(
            id: repo.newId(user.uid),
            name: r.name.text.trim(),
            strength: r.strength.text.trim(),
            form: r.form,
            instructions: r.instructions.text.trim(),
            startDate: DateTime.utc(_start.year, _start.month, _start.day),
            prescriber: _prescriber.text.trim(),
            notes: [
              if (supply.isNotEmpty) supply,
              'Read from the prescription file and checked by you.',
            ].join('. '),
            documentId: _doc!.id,
            createdAt: now,
            updatedAt: now,
          ),
          isNew: true,
        );
      }
      if (!mounted) return;
      _leave();
      showError(
        context,
        chosen.length == 1
            ? '1 medication added'
            : '${chosen.length} medications added',
      );
    } catch (_) {
      if (mounted) showError(context, 'Could not save. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _leave() {
    if (widget.afterSave || !context.canPop()) {
      context.pushReplacement('/records/${widget.documentId}');
    } else {
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(documentProvider(widget.documentId));
    final doc = async.value;
    if (doc != null && !_started) {
      // Start reading after this frame, once the record has loaded.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_started) _read(doc);
      });
    }
    if (doc == null && !async.isLoading) {
      return const NarrowPage(
        title: 'Medications on this prescription',
        children: [Text('This record no longer exists.')],
      );
    }
    final text = Theme.of(context).textTheme;
    final fmt = DateFormat.yMMMMd();
    final selected = _rows.where((r) => r.selected).length;

    Widget manualButton() => OutlinedButton(
      onPressed: () => context.pushReplacement(
        '/medications/new?document=${widget.documentId}',
      ),
      child: const Text('Add a medication myself'),
    );

    return NarrowPage(
      title: 'Medications on this prescription',
      children: [
        switch (_stage) {
          _Stage.reading => const Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Column(
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 12),
                Text('Reading the prescription on this device...'),
              ],
            ),
          ),
          _Stage.unreadable => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                doc?.attachment == null
                    ? 'This record has no file to read.'
                    : 'Photos of prescriptions can be read in the Android '
                          'and iOS apps. Here, only PDF files can be read.',
              ),
              const SizedBox(height: 16),
              manualButton(),
            ],
          ),
          _Stage.failed => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'The file could not be read. You can add the '
                'medications yourself.',
              ),
              const SizedBox(height: 16),
              manualButton(),
            ],
          ),
          _Stage.ready when _rows.isEmpty => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'No medications were found in this file. Handwritten or '
                'unclear prescriptions often can\'t be read. If this is a '
                'glasses or contact lens prescription, add it to your vision '
                'history instead.',
              ),
              const SizedBox(height: 16),
              manualButton(),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => context.pushReplacement(
                  '/vision/new?document=${widget.documentId}',
                ),
                child: const Text('Add to vision history'),
              ),
            ],
          ),
          _Stage.ready => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(12),
                  child: Text(
                    'These were read automatically from the file and may be '
                    'wrong or incomplete. Check each one against the '
                    'prescription before adding it. Nothing is saved until '
                    'you tap Add.',
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _prescriber,
                decoration: const InputDecoration(labelText: 'Prescriber'),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Start date'),
                subtitle: Text(fmt.format(_start)),
                trailing: const Icon(Icons.edit_calendar_outlined),
                onTap: _pickStart,
              ),
              for (final (i, r) in _rows.indexed) ...[
                const Divider(height: 24),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: r.selected,
                  onChanged: (v) => setState(() => r.selected = v ?? false),
                  title: Text('Medication ${i + 1}', style: text.titleMedium),
                  subtitle: r.duplicate
                      ? const Text('Already in your medication list')
                      : null,
                ),
                TextField(
                  controller: r.name,
                  decoration: const InputDecoration(labelText: 'Name'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: r.strength,
                  decoration: const InputDecoration(labelText: 'Strength'),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<MedicationForm>(
                  isExpanded: true,
                  initialValue: r.form,
                  decoration: const InputDecoration(labelText: 'Form'),
                  items: [
                    for (final f in MedicationForm.values)
                      DropdownMenuItem(value: f, child: Text(f.label)),
                  ],
                  onChanged: (v) => setState(() => r.form = v ?? r.form),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: r.instructions,
                  decoration: const InputDecoration(labelText: 'Directions'),
                  minLines: 1,
                  maxLines: 3,
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: r.supply,
                  decoration: const InputDecoration(
                    labelText: 'Quantity and refills (saved in notes)',
                  ),
                ),
              ],
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _busy || selected == 0 ? null : _add,
                child: Text(
                  selected == 1
                      ? 'Add 1 medication'
                      : 'Add $selected medications',
                ),
              ),
            ],
          ),
        },
        const SizedBox(height: 8),
        TextButton(
          onPressed: _busy ? null : _leave,
          child: const Text('Not now'),
        ),
      ],
    );
  }
}

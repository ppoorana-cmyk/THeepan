import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/health_document.dart';
import '../../models/vision_prescription.dart';
import '../../providers.dart';
import '../../widgets/form_helpers.dart';

/// Add or edit an eye prescription (SRS 3.3).
class VisionEditScreen extends ConsumerStatefulWidget {
  const VisionEditScreen({super.key, this.id, this.fromDocument});
  final String? id;

  /// For a new prescription: the uploaded record it is copied from.
  final String? fromDocument;
  @override
  ConsumerState<VisionEditScreen> createState() => _VisionEditScreenState();
}

class _EyeControllers {
  final sphere = TextEditingController();
  final cylinder = TextEditingController();
  final axis = TextEditingController();
  final add = TextEditingController();
  final prism = TextEditingController();
  PrismBase? base;

  void load(EyeValues v) {
    sphere.text = v.sphere == null ? '' : Rx.diopters(v.sphere);
    cylinder.text = v.cylinder == null ? '' : Rx.diopters(v.cylinder);
    axis.text = v.axis?.toString() ?? '';
    add.text = v.add == null ? '' : Rx.diopters(v.add);
    prism.text = v.prism?.toString() ?? '';
    base = v.prismBase;
  }

  EyeValues read() => EyeValues(
    sphere: Rx.parseDiopters(sphere.text),
    cylinder: Rx.parseDiopters(cylinder.text),
    axis: int.tryParse(axis.text.trim()),
    add: Rx.parseDiopters(add.text),
    prism: double.tryParse(prism.text.trim()),
    prismBase: prism.text.trim().isEmpty ? null : base,
  );

  void dispose() {
    for (final c in [sphere, cylinder, axis, add, prism]) {
      c.dispose();
    }
  }
}

class _VisionEditScreenState extends ConsumerState<VisionEditScreen> {
  final _form = GlobalKey<FormState>();
  final _r = _EyeControllers();
  final _l = _EyeControllers();
  final _provider = TextEditingController();
  final _notes = TextEditingController();
  final _pd = TextEditingController();
  final _pdR = TextEditingController();
  final _pdL = TextEditingController();
  PrescriptionType _type = PrescriptionType.glasses;
  DateTime _date = DateTime.now();
  DateTime? _expires;
  bool _monoPd = false;
  String? _documentId;
  VisionPrescription? _existing;
  bool _busy = false;

  bool get _isNew => widget.id == null;

  @override
  void dispose() {
    _r.dispose();
    _l.dispose();
    for (final c in [_provider, _notes, _pd, _pdR, _pdL]) {
      c.dispose();
    }
    super.dispose();
  }

  bool _prefilled = false;

  /// Starts a new prescription from an uploaded record: links it and copies
  /// the date and provider. The eye values are entered by the user.
  void _prefill(HealthDocument d) {
    if (_prefilled) return;
    _prefilled = true;
    _documentId = d.id;
    _date = localCalendarDay(d.recordDate);
    _provider.text = d.provider;
  }

  void _load(VisionPrescription rx) {
    if (_existing != null) return;
    _existing = rx;
    _r.load(rx.right);
    _l.load(rx.left);
    _provider.text = rx.provider;
    _notes.text = rx.notes;
    _type = rx.type;
    _date = localCalendarDay(rx.date);
    _expires = (rx.expirationDate == null
        ? null
        : localCalendarDay(rx.expirationDate!));
    _documentId = rx.documentId;
    _monoPd = rx.pdRight != null || rx.pdLeft != null;
    _pd.text = rx.pd?.toString() ?? '';
    _pdR.text = rx.pdRight?.toString() ?? '';
    _pdL.text = rx.pdLeft?.toString() ?? '';
  }

  DateTime _utcDay(DateTime d) => DateTime.utc(d.year, d.month, d.day);

  Future<void> _pickDate({required bool expiry}) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: expiry
          ? (_expires ?? DateTime(_date.year + 2, _date.month, _date.day))
          : _date,
      firstDate: DateTime(1950),
      lastDate: expiry ? DateTime(now.year + 10) : now,
      helpText: expiry ? 'Expiration date' : 'Prescription date',
    );
    if (picked == null) return;
    setState(() => expiry ? _expires = picked : _date = picked);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final right = _r.read();
    final left = _l.read();
    if (right.isEmpty && left.isEmpty) {
      showError(context, 'Enter values for at least one eye.');
      return;
    }
    final user = ref.read(authStateProvider).value;
    if (user == null) return;
    final repo = ref.read(visionRepositoryProvider);
    final now = DateTime.now().toUtc();
    final rx = VisionPrescription(
      id: _existing?.id ?? repo.newId(user.uid),
      date: _utcDay(_date),
      type: _type,
      provider: _provider.text.trim(),
      expirationDate: _expires == null ? null : _utcDay(_expires!),
      right: right,
      left: left,
      pd: _monoPd ? null : double.tryParse(_pd.text.trim()),
      pdRight: _monoPd ? double.tryParse(_pdR.text.trim()) : null,
      pdLeft: _monoPd ? double.tryParse(_pdL.text.trim()) : null,
      notes: _notes.text.trim(),
      // Saving from this form means the user entered or reviewed the values.
      source: _existing?.source == ValueSource.extracted
          ? ValueSource.extractedVerified
          : (_existing?.source ?? ValueSource.manual),
      documentId: _documentId,
      createdAt: _existing?.createdAt ?? now,
      updatedAt: now,
    );
    setState(() => _busy = true);
    try {
      await repo.save(user.uid, rx, isNew: _isNew);
      if (!mounted) return;
      if (_isNew) {
        context.pushReplacement('/vision/${rx.id}');
      } else {
        context.pop();
      }
    } catch (_) {
      if (mounted) showError(context, 'Could not save. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String? Function(String?) _dioValidator(String? Function(double?) check) =>
      (v) {
        try {
          return check(Rx.parseDiopters(v ?? ''));
        } on FormatException catch (e) {
          return e.message;
        }
      };

  Widget _cell(
    TextEditingController c,
    String hint,
    String? Function(String?) validator, {
    bool integer = false,
  }) => Padding(
    padding: const EdgeInsets.all(4),
    child: TextFormField(
      controller: c,
      decoration: InputDecoration(
        hintText: hint,
        isDense: true,
        border: const OutlineInputBorder(),
      ),
      keyboardType: TextInputType.numberWithOptions(
        signed: !integer,
        decimal: !integer,
      ),
      textAlign: TextAlign.end,
      validator: validator,
      autovalidateMode: AutovalidateMode.onUserInteraction,
    ),
  );

  TableRow _row(String label, String help, Widget right, Widget left) =>
      TableRow(
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 12, right: 4),
            child: Tooltip(message: help, child: Text(label)),
          ),
          right,
          left,
        ],
      );

  Widget _baseDropdown(_EyeControllers e) => Padding(
    padding: const EdgeInsets.all(4),
    child: DropdownButtonFormField<PrismBase?>(
      isExpanded: true,
      initialValue: e.base,
      isDense: true,
      decoration: const InputDecoration(border: OutlineInputBorder()),
      items: [
        const DropdownMenuItem(value: null, child: Text('—')),
        for (final b in PrismBase.values)
          DropdownMenuItem(value: b, child: Text(b.code)),
      ],
      onChanged: (v) => setState(() => e.base = v),
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (!_isNew) {
      final async = ref.watch(visionProvider);
      final rx = async.value?.where((r) => r.id == widget.id).firstOrNull;
      if (rx == null) {
        return Scaffold(
          appBar: AppBar(title: const Text('Edit prescription')),
          body: Center(
            child: async.isLoading
                ? const CircularProgressIndicator()
                : const Text('This prescription no longer exists.'),
          ),
        );
      }
      _load(rx);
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
    final text = Theme.of(context).textTheme;

    return NarrowPage(
      title: _isNew ? 'Add prescription' : 'Edit prescription',
      children: [
        if (_existing?.source == ValueSource.extracted)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                'These values were extracted from a document and '
                'have not been verified. Check each one against your '
                'prescription, then save.',
              ),
            ),
          ),
        SegmentedButton<PrescriptionType>(
          segments: [
            for (final t in PrescriptionType.values)
              ButtonSegment(value: t, label: Text(t.label)),
          ],
          selected: {_type},
          onSelectionChanged: (s) => setState(() => _type = s.first),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Prescription date'),
          subtitle: Text(fmt.format(_date)),
          trailing: const Icon(Icons.edit_calendar_outlined),
          onTap: () => _pickDate(expiry: false),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Expiration date (optional)'),
          subtitle: Text(_expires == null ? 'Not set' : fmt.format(_expires!)),
          trailing: _expires == null
              ? const Icon(Icons.edit_calendar_outlined)
              : IconButton(
                  tooltip: 'Clear expiration date',
                  icon: const Icon(Icons.clear),
                  onPressed: () => setState(() => _expires = null),
                ),
          onTap: () => _pickDate(expiry: true),
        ),
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _provider,
                decoration: const InputDecoration(
                  labelText: 'Eye care provider (optional)',
                  hintText: 'e.g. Bright Eyes Optometry',
                ),
              ),
              const SizedBox(height: 16),
              Text('Values', style: text.titleMedium),
              Text(
                'Copy them as written. Use "plano" or 0 for no correction. '
                'Leave a box empty if it is not on your prescription.',
                style: text.bodySmall,
              ),
              const SizedBox(height: 8),
              Table(
                columnWidths: const {
                  0: FlexColumnWidth(0.9),
                  1: FlexColumnWidth(1),
                  2: FlexColumnWidth(1),
                },
                children: [
                  TableRow(
                    children: [
                      const SizedBox(),
                      Center(child: Text('Right (OD)', style: text.labelLarge)),
                      Center(child: Text('Left (OS)', style: text.labelLarge)),
                    ],
                  ),
                  _row(
                    'Sphere',
                    'SPH: the main lens power',
                    _cell(_r.sphere, '-1.25', _dioValidator(Rx.validateSphere)),
                    _cell(_l.sphere, '-1.25', _dioValidator(Rx.validateSphere)),
                  ),
                  _row(
                    'Cylinder',
                    'CYL: correction for astigmatism',
                    _cell(
                      _r.cylinder,
                      '-0.50',
                      _dioValidator(Rx.validateCylinder),
                    ),
                    _cell(
                      _l.cylinder,
                      '-0.50',
                      _dioValidator(Rx.validateCylinder),
                    ),
                  ),
                  _row(
                    'Axis',
                    'Angle (1-180) that goes with the cylinder',
                    _cell(
                      _r.axis,
                      '90',
                      (v) => _axisCheck(v, _r),
                      integer: true,
                    ),
                    _cell(
                      _l.axis,
                      '90',
                      (v) => _axisCheck(v, _l),
                      integer: true,
                    ),
                  ),
                  _row(
                    'Add',
                    'Extra power for reading (bifocals, progressives)',
                    _cell(_r.add, '+2.00', _dioValidator(Rx.validateAdd)),
                    _cell(_l.add, '+2.00', _dioValidator(Rx.validateAdd)),
                  ),
                  _row(
                    'Prism',
                    'Prism in prism dioptres',
                    _cell(_r.prism, '', _prismCheck),
                    _cell(_l.prism, '', _prismCheck),
                  ),
                  _row(
                    'Base',
                    'Direction of the prism',
                    _baseDropdown(_r),
                    _baseDropdown(_l),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text('Pupillary distance (PD)', style: text.titleMedium),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Separate value for each eye'),
                value: _monoPd,
                onChanged: (v) => setState(() => _monoPd = v),
              ),
              if (_monoPd)
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _pdR,
                        decoration: const InputDecoration(
                          labelText: 'Right PD (mm)',
                        ),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        validator: (v) => _pdCheck(v, mono: true),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _pdL,
                        decoration: const InputDecoration(
                          labelText: 'Left PD (mm)',
                        ),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        validator: (v) => _pdCheck(v, mono: true),
                      ),
                    ),
                  ],
                )
              else
                TextFormField(
                  controller: _pd,
                  decoration: const InputDecoration(
                    labelText: 'PD (mm, optional)',
                    hintText: 'e.g. 63',
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: (v) => _pdCheck(v),
                ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String?>(
                // Rebuild once a record has been copied in, since
                // initialValue is only read when the field is created.
                key: ValueKey('linked-$_prefilled'),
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
              const SizedBox(height: 12),
              TextFormField(
                controller: _notes,
                decoration: const InputDecoration(
                  labelText: 'Notes (optional)',
                ),
                minLines: 2,
                maxLines: 4,
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: const Text('Save prescription'),
        ),
      ],
    );
  }

  String? _axisCheck(String? v, _EyeControllers e) {
    final t = v?.trim() ?? '';
    final axis = t.isEmpty ? null : int.tryParse(t);
    if (t.isNotEmpty && axis == null) return 'Whole number';
    double? cyl;
    try {
      cyl = Rx.parseDiopters(e.cylinder.text);
    } on FormatException {
      cyl = null;
    }
    return Rx.validateAxis(axis, cyl);
  }

  String? _prismCheck(String? v) {
    final t = v?.trim() ?? '';
    if (t.isEmpty) return null;
    final p = double.tryParse(t);
    return p == null ? 'Enter a number' : Rx.validatePrism(p);
  }

  String? _pdCheck(String? v, {bool mono = false}) {
    final t = v?.trim() ?? '';
    if (t.isEmpty) return null;
    final p = double.tryParse(t);
    return p == null ? 'Enter a number' : Rx.validatePd(p, monocular: mono);
  }
}

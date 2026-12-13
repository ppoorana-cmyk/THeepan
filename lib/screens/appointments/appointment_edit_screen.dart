import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/appointment.dart';
import '../../providers.dart';
import '../../widgets/form_helpers.dart';

/// Add or edit an appointment and its reminder (SRS 3.7).
class AppointmentEditScreen extends ConsumerStatefulWidget {
  const AppointmentEditScreen({super.key, this.id});
  final String? id;
  @override
  ConsumerState<AppointmentEditScreen> createState() =>
      _AppointmentEditScreenState();
}

class _AppointmentEditScreenState extends ConsumerState<AppointmentEditScreen> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _provider = TextEditingController();
  final _location = TextEditingController();
  final _notes = TextEditingController();
  DateTime _at = () {
    final n = DateTime.now().add(const Duration(days: 1));
    return DateTime(n.year, n.month, n.day, 9);
  }();
  int? _reminder = 1440;
  AppointmentStatus _status = AppointmentStatus.scheduled;
  Appointment? _existing;
  bool _busy = false;

  bool get _isNew => widget.id == null;

  @override
  void dispose() {
    for (final c in [_title, _provider, _location, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  void _load(Appointment a) {
    if (_existing != null) return;
    _existing = a;
    _title.text = a.title;
    _provider.text = a.provider;
    _location.text = a.location;
    _notes.text = a.notes;
    _at = a.startsAt.toLocal();
    _reminder = a.reminderMinutes;
    _status = a.status;
  }

  Future<void> _pickWhen() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _at,
      firstDate: DateTime(now.year - 20),
      lastDate: DateTime(now.year + 5),
      helpText: 'Appointment date',
    );
    if (d == null || !mounted) return;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_at),
      helpText: 'Appointment time',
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

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final user = ref.read(authStateProvider).value;
    if (user == null) return;
    final repo = ref.read(appointmentRepositoryProvider);
    final now = DateTime.now().toUtc();
    final a = Appointment(
      id: _existing?.id ?? repo.newId(user.uid),
      title: _title.text.trim(),
      provider: _provider.text.trim(),
      startsAt: _at.toUtc(),
      location: _location.text.trim(),
      notes: _notes.text.trim(),
      reminderMinutes: _reminder,
      status: _status,
      createdAt: _existing?.createdAt ?? now,
      updatedAt: now,
    );
    setState(() => _busy = true);
    try {
      await repo.save(user.uid, a, isNew: _isNew);
      if (_reminder != null) {
        // Ask once; NotificationSync schedules it when the list updates.
        await ref.read(notificationServiceProvider).requestPermission();
        ref.invalidate(notificationAvailabilityProvider);
      }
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
        title: const Text('Delete this appointment?'),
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
    await ref.read(appointmentRepositoryProvider).delete(user.uid, widget.id!);
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    if (!_isNew) {
      final all = ref.watch(appointmentsProvider).value;
      final a = all?.where((a) => a.id == widget.id).firstOrNull;
      if (a == null) {
        return Scaffold(
          appBar: AppBar(title: const Text('Appointment')),
          body: Center(
            child: all == null
                ? const CircularProgressIndicator()
                : const Text('This appointment was not found.'),
          ),
        );
      }
      _load(a);
    }
    final reminderAt = _reminder == null
        ? null
        : _at.subtract(Duration(minutes: _reminder!));
    return Scaffold(
      appBar: AppBar(
        title: Text(_isNew ? 'Add appointment' : 'Edit appointment'),
        actions: [
          if (!_isNew)
            IconButton(
              tooltip: 'Delete appointment',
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
                TextFormField(
                  controller: _title,
                  decoration: const InputDecoration(
                    labelText: 'What is it for?',
                    hintText: 'e.g. Eye exam, annual check-up',
                  ),
                  textCapitalization: TextCapitalization.sentences,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _provider,
                  decoration: const InputDecoration(
                    labelText: 'Provider or clinic',
                  ),
                  validator: (v) =>
                      (v ?? '').trim().isEmpty && _title.text.trim().isEmpty
                      ? 'Enter a provider or what the appointment is for'
                      : null,
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.event),
                  title: const Text('Date and time'),
                  subtitle: Text(DateFormat.yMMMEd().add_jm().format(_at)),
                  onTap: _pickWhen,
                ),
                TextFormField(
                  controller: _location,
                  decoration: const InputDecoration(
                    labelText: 'Location (optional)',
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int?>(
                  initialValue: _reminder,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Reminder'),
                  items: [
                    for (final m in reminderChoices)
                      DropdownMenuItem(value: m, child: Text(reminderLabel(m))),
                  ],
                  onChanged: (v) => setState(() => _reminder = v),
                ),
                if (reminderAt != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      'Reminder from '
                      '${DateFormat.MMMEd().add_jm().format(reminderAt)}: a '
                      'phone notification on Android and iOS (if allowed), '
                      'and a notice in the app.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                if (!_isNew) ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<AppointmentStatus>(
                    initialValue: _status,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Status'),
                    items: [
                      for (final s in AppointmentStatus.values)
                        DropdownMenuItem(value: s, child: Text(s.label)),
                    ],
                    onChanged: (v) => setState(() => _status = v!),
                  ),
                ],
                const SizedBox(height: 12),
                TextFormField(
                  controller: _notes,
                  decoration: const InputDecoration(
                    labelText: 'Notes (optional)',
                    hintText: 'Questions to ask, what to bring',
                  ),
                  maxLines: 3,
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

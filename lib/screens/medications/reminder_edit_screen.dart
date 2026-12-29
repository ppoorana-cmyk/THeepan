import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/medication.dart';
import '../../providers.dart';
import '../../widgets/form_helpers.dart';
import 'reminder_notice.dart';

/// Set up a reminder schedule. Saving shows a summary to review first
/// (SRS 9, "Add a medication and reminder").
class ReminderEditScreen extends ConsumerStatefulWidget {
  const ReminderEditScreen({
    super.key,
    required this.medicationId,
    this.reminderId,
  });
  final String medicationId;
  final String? reminderId;
  @override
  ConsumerState<ReminderEditScreen> createState() => _ReminderEditScreenState();
}

class _ReminderEditScreenState extends ConsumerState<ReminderEditScreen> {
  final _instructions = TextEditingController();
  List<DoseTime> _times = [const DoseTime(8, 0)];
  Frequency _frequency = Frequency.daily;
  Set<int> _weekdays = {};
  int _everyN = 2;
  DateTime _start = DateTime.now();
  DateTime? _end;
  ReminderSchedule? _existing;
  bool _busy = false;

  bool get _isNew => widget.reminderId == null;
  static const _dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  @override
  void dispose() {
    _instructions.dispose();
    super.dispose();
  }

  void _load(ReminderSchedule r) {
    if (_existing != null) return;
    _existing = r;
    _times = [...r.times]..sort();
    _frequency = r.frequency;
    _weekdays = {...r.weekdays};
    _everyN = r.everyNDays;
    _start = localCalendarDay(r.startDate);
    _end = (r.endDate == null ? null : localCalendarDay(r.endDate!));
    _instructions.text = r.instructions;
  }

  String _fmtTime(DoseTime t) =>
      DateFormat.jm().format(DateTime(2000, 1, 1, t.hour, t.minute));
  DateTime _day(DateTime d) => DateTime.utc(d.year, d.month, d.day);

  ReminderSchedule _build(String uid) {
    final now = DateTime.now().toUtc();
    return ReminderSchedule(
      id:
          _existing?.id ??
          ref.read(medicationRepositoryProvider).newReminderId(uid),
      medicationId: widget.medicationId,
      times: [..._times]..sort(),
      frequency: _frequency,
      weekdays: _frequency == Frequency.weekdays ? _weekdays : const {},
      everyNDays: _everyN,
      startDate: _day(_start),
      endDate: _end == null ? null : _day(_end!),
      instructions: _instructions.text.trim(),
      paused: _existing?.paused ?? false,
      createdAt: _existing?.createdAt ?? now,
      updatedAt: now,
    );
  }

  Future<void> _addTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 20, minute: 0),
    );
    if (picked == null) return;
    final t = DoseTime(picked.hour, picked.minute);
    if (_times.contains(t)) {
      if (mounted) showError(context, 'That time is already in the list.');
      return;
    }
    setState(() => _times = [..._times, t]..sort());
  }

  Future<void> _editTime(int i) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _times[i].hour, minute: _times[i].minute),
    );
    if (picked == null) return;
    setState(() {
      _times = [..._times]..[i] = DoseTime(picked.hour, picked.minute);
      _times.sort();
    });
  }

  Future<void> _pick({required bool end}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: end ? (_end ?? _start) : _start,
      firstDate: end ? _start : DateTime(DateTime.now().year - 1),
      lastDate: DateTime(DateTime.now().year + 5),
    );
    if (picked != null) setState(() => end ? _end = picked : _start = picked);
  }

  Future<void> _review(Medication med) async {
    final uid = ref.read(authStateProvider).value?.uid;
    if (uid == null) return;
    final r = _build(uid);
    final problems = r.problems();
    if (problems.isNotEmpty) {
      showError(context, problems.first);
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Review your reminder'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(med.displayName, style: Theme.of(c).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(r.summary(_fmtTime, DateFormat.yMMMd().format)),
            if (r.instructions.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('Note: ${r.instructions}'),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => c.pop(false),
            child: const Text('Change'),
          ),
          FilledButton(
            onPressed: () => c.pop(true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final repo = ref.read(medicationRepositoryProvider);
      await repo.saveReminder(uid, r, isNew: _isNew);
      final notifications = ref.read(notificationServiceProvider);
      await notifications.requestPermission();
      // The schedule itself is updated by NotificationSync when the
      // reminder list changes.

      ref.invalidate(notificationAvailabilityProvider);
      if (mounted) context.pop();
    } catch (_) {
      if (mounted) showError(context, 'Could not save. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final uid = ref.read(authStateProvider).value?.uid;
    if (uid == null || _existing == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete this reminder?'),
        content: const Text('To stop it for a while instead, pause it.'),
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
    if (ok != true) return;
    await ref
        .read(medicationRepositoryProvider)
        .deleteReminder(uid, _existing!.id);
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final meds = ref.watch(medicationsProvider).value ?? const <Medication>[];
    final med = meds.where((m) => m.id == widget.medicationId).firstOrNull;
    if (!_isNew) {
      final r = (ref.watch(remindersProvider).value ?? const [])
          .where((x) => x.id == widget.reminderId)
          .firstOrNull;
      if (r != null) _load(r);
    }
    if (med == null || (!_isNew && _existing == null)) {
      return Scaffold(
        appBar: AppBar(title: const Text('Reminder')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final fmt = DateFormat.yMMMMd();
    final text = Theme.of(context).textTheme;

    return NarrowPage(
      title: _isNew ? 'Add reminder' : 'Edit reminder',
      children: [
        Text(med.displayName, style: text.titleLarge),
        if (med.instructions.isNotEmpty) Text(med.instructions),
        const SizedBox(height: 16),
        Text('Times', style: text.titleMedium),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (i, t) in _times.indexed)
              InputChip(
                label: Text(_fmtTime(t)),
                onPressed: () => _editTime(i),
                onDeleted: _times.length > 1
                    ? () => setState(() => _times = [..._times]..removeAt(i))
                    : null,
                deleteButtonTooltipMessage: 'Remove ${_fmtTime(t)}',
              ),
            ActionChip(
              avatar: const Icon(Icons.add, size: 18),
              label: const Text('Add time'),
              onPressed: _addTime,
            ),
          ],
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<Frequency>(
          isExpanded: true,
          initialValue: _frequency,
          decoration: const InputDecoration(labelText: 'How often'),
          items: [
            for (final f in Frequency.values)
              DropdownMenuItem(value: f, child: Text(f.label)),
          ],
          onChanged: (v) => setState(() => _frequency = v ?? _frequency),
        ),
        if (_frequency == Frequency.weekdays) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            children: [
              for (var d = 1; d <= 7; d++)
                FilterChip(
                  label: Text(_dayNames[d - 1]),
                  selected: _weekdays.contains(d),
                  onSelected: (on) => setState(() {
                    _weekdays = {..._weekdays};
                    on ? _weekdays.add(d) : _weekdays.remove(d);
                  }),
                ),
            ],
          ),
        ],
        if (_frequency == Frequency.everyNDays)
          Row(
            children: [
              const Text('Every'),
              IconButton(
                tooltip: 'Fewer days',
                icon: const Icon(Icons.remove_circle_outline),
                onPressed: _everyN > 2 ? () => setState(() => _everyN--) : null,
              ),
              Text('$_everyN', style: text.titleMedium),
              IconButton(
                tooltip: 'More days',
                icon: const Icon(Icons.add_circle_outline),
                onPressed: _everyN < 90
                    ? () => setState(() => _everyN++)
                    : null,
              ),
              const Flexible(child: Text('days, counted from the start date')),
            ],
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
          subtitle: Text(_end == null ? 'No end date' : fmt.format(_end!)),
          trailing: _end == null
              ? const Icon(Icons.edit_calendar_outlined)
              : IconButton(
                  tooltip: 'Clear end date',
                  icon: const Icon(Icons.clear),
                  onPressed: () => setState(() => _end = null),
                ),
          onTap: () => _pick(end: true),
        ),
        TextFormField(
          controller: _instructions,
          decoration: const InputDecoration(
            labelText: 'Note to show with the reminder (optional)',
            hintText: 'e.g. Take with food',
          ),
        ),
        const SizedBox(height: 16),
        const ReminderNotice(),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _busy ? null : () => _review(med),
          child: const Text('Review and save'),
        ),
        if (!_isNew)
          TextButton(onPressed: _delete, child: const Text('Delete reminder')),
      ],
    );
  }
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../models/user_profile.dart';
import '../providers.dart';
import '../widgets/form_helpers.dart';

/// SRS 3.1: name, date of birth, units, time zone, emergency contact.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});
  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  static const _timeZones = [
    'America/St_Johns',
    'America/Halifax',
    'America/Toronto',
    'America/Winnipeg',
    'America/Regina',
    'America/Edmonton',
    'America/Vancouver',
    'America/New_York',
    'America/Chicago',
    'America/Denver',
    'America/Phoenix',
    'America/Los_Angeles',
    'America/Anchorage',
    'Pacific/Honolulu',
  ];

  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _ecName = TextEditingController();
  final _ecPhone = TextEditingController();
  DateTime? _dob;
  UnitSystem _units = UnitSystem.metric;
  String _tz = 'America/Toronto';
  bool _loaded = false;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _ecName.dispose();
    _ecPhone.dispose();
    super.dispose();
  }

  void _load(UserProfile? p) {
    if (_loaded || p == null) return;
    _loaded = true;
    _name.text = p.displayName;
    _ecName.text = p.emergencyContactName ?? '';
    _ecPhone.text = p.emergencyContactPhone ?? '';
    _dob = p.dateOfBirth;
    _units = p.unitSystem;
    _tz = _timeZones.contains(p.timeZone) ? p.timeZone : 'America/Toronto';
  }

  Future<void> _pickDob() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dob ?? DateTime(now.year - 30),
      firstDate: DateTime(1900),
      lastDate: DateTime(now.year - 18, now.month, now.day),
      helpText: 'Date of birth',
    );
    if (picked != null) setState(() => _dob = picked);
  }

  Future<void> _save(UserProfile base) async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(profileRepositoryProvider)
          .save(
            base.copyWith(
              displayName: _name.text.trim(),
              dateOfBirth: _dob,
              unitSystem: _units,
              timeZone: _tz,
              emergencyContactName: _ecName.text.trim(),
              emergencyContactPhone: _ecPhone.text.trim(),
            ),
          );
      if (mounted) showError(context, 'Profile saved');
    } catch (_) {
      // Form fields keep their values so nothing typed is lost (SRS 7).
      if (mounted) showError(context, 'Could not save. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authStateProvider).value;
    final profile = ref.watch(profileProvider).value;
    _load(profile);
    final base = profile ?? UserProfile(uid: user?.uid ?? '', displayName: '');

    return NarrowPage(
      title: 'Profile and settings',
      children: [
        Form(
          key: _form,
          child: Column(
            children: [
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Name'),
                validator: (v) => requiredField(v, 'name'),
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Date of birth'),
                subtitle: Text(
                  _dob == null ? 'Not set' : DateFormat.yMMMMd().format(_dob!),
                ),
                trailing: const Icon(Icons.edit_calendar_outlined),
                onTap: _pickDob,
              ),
              DropdownButtonFormField<UnitSystem>(
                isExpanded: true,
                initialValue: _units,
                decoration: const InputDecoration(labelText: 'Units'),
                items: [
                  for (final u in UnitSystem.values)
                    DropdownMenuItem(value: u, child: Text(u.label)),
                ],
                onChanged: (v) => setState(() => _units = v ?? _units),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _tz,
                decoration: const InputDecoration(labelText: 'Time zone'),
                items: [
                  for (final tz in _timeZones)
                    DropdownMenuItem(value: tz, child: Text(tz)),
                ],
                onChanged: (v) => setState(() => _tz = v ?? _tz),
              ),
              const SizedBox(height: 24),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Emergency contact (optional)',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              TextFormField(
                controller: _ecName,
                decoration: const InputDecoration(labelText: 'Contact name'),
              ),
              TextFormField(
                controller: _ecPhone,
                decoration: const InputDecoration(
                  labelText: 'Contact phone',
                  hintText: '+1 555 123 4567',
                ),
                keyboardType: TextInputType.phone,
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: _busy || user == null ? null : () => _save(base),
          child: const Text('Save'),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () async {
            await ref.read(authServiceProvider).signOut();
          },
          child: const Text('Sign out'),
        ),
        const SizedBox(height: 24),
        Semantics(
          header: true,
          child: Text(
            'Your data',
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.privacy_tip_outlined),
          title: const Text('Privacy and data use'),
          subtitle: const Text('The notice you accepted, and your choices'),
          onTap: () => context.push('/privacy'),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.password),
          title: const Text('Change password'),
          onTap: () => context.push('/change-password'),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.download_outlined),
          title: const Text('Export your information'),
          subtitle: const Text('Choose what to include and save a copy'),
          onTap: () => context.push('/export'),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.history),
          title: const Text('Activity log'),
          subtitle: const Text('Sign-ins, changes, files opened and exports'),
          onTap: () => context.push('/activity'),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(
            Icons.delete_forever_outlined,
            color: Theme.of(context).colorScheme.error,
          ),
          title: const Text('Delete account'),
          subtitle: const Text('Permanently remove your account and data'),
          onTap: () => context.push('/delete-account'),
        ),
      ],
    );
  }
}

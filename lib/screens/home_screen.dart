import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../providers.dart';
import '../widgets/safety_banner.dart';
import 'appointments/appointments_screen.dart';

/// SRS 7: key actions (medications, add record, reminders) on the main screen.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider).value;
    final name = (profile?.displayName.isNotEmpty ?? false)
        ? profile!.displayName
        : 'there';
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Health Records'),
        actions: [
          IconButton(
            tooltip: 'Profile and settings',
            icon: const Icon(Icons.person_outline),
            onPressed: () => context.push('/profile'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Hi $name', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 16),
          const AppointmentReminderBanner(),
          _Action(
            icon: Icons.note_add_outlined,
            label: 'Add a record',
            note: 'Upload a document or enter details',
            onTap: () => context.push('/records/new'),
          ),
          _Action(
            icon: Icons.folder_open_outlined,
            label: 'My records',
            note: 'Search and view your documents',
            onTap: () => context.push('/records'),
          ),
          _Action(
            icon: Icons.medication_outlined,
            label: 'My medications',
            note: 'Your list, purchases and reminders',
            onTap: () => context.push('/medications'),
          ),
          _Action(
            icon: Icons.alarm,
            label: "Today's reminders",
            note: 'Mark doses taken or skipped',
            onTap: () => context.push('/today'),
          ),
          _Action(
            icon: Icons.visibility_outlined,
            label: 'Vision history',
            note: 'Eye prescriptions and comparisons',
            onTap: () => context.push('/vision'),
          ),
          _Action(
            icon: Icons.monitor_heart_outlined,
            label: 'Measurements',
            note: 'Weight, blood pressure and more over time',
            onTap: () => context.push('/measurements'),
          ),
          _Action(
            icon: Icons.event_outlined,
            label: 'Appointments',
            note: 'Upcoming visits and reminders',
            onTap: () => context.push('/appointments'),
          ),
          _Action(
            icon: Icons.local_library_outlined,
            label: 'Wellness information',
            note: 'General guidance with sources',
            onTap: () => context.push('/wellness'),
          ),
          const SizedBox(height: 16),
          const SafetyBanner(),
        ],
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({
    required this.icon,
    required this.label,
    required this.note,
    this.onTap,
  });
  final IconData icon;
  final String label;
  final String note;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: Icon(icon),
        title: Text(label),
        subtitle: Text(note),
        enabled: onTap != null,
        onTap: onTap,
        trailing: onTap != null ? const Icon(Icons.chevron_right) : null,
      ),
    );
  }
}

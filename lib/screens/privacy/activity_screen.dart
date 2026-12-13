import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers.dart';
import '../../services/export_service.dart';

/// The user's own activity log (SRS 6: audit records for access and
/// sensitive changes).
class ActivityScreen extends ConsumerWidget {
  const ActivityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(activityProvider);
    final events = async.value ?? const [];
    final fmt = DateFormat.yMMMd().add_jm();
    return Scaffold(
      appBar: AppBar(title: const Text('Activity log')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: async.isLoading && events.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.all(8),
                  children: [
                    const Padding(
                      padding: EdgeInsets.all(8),
                      child: Text(
                        'Sign-ins, changes to your information, files you '
                        'opened and exports you created, newest first. It is '
                        'kept until you delete your account. The log notes '
                        'what happened, not the health details themselves, '
                        'and it cannot be edited.',
                      ),
                    ),
                    if (events.isEmpty)
                      const ListTile(title: Text('No activity yet.')),
                    for (final e in events)
                      ListTile(
                        dense: true,
                        leading: const Icon(Icons.history),
                        title: Text(describeAuditAction(e.action)),
                        subtitle: Text(
                          [
                            e.at == null
                                ? 'Just now'
                                : fmt.format(e.at!.toLocal()),
                            if (e.platform != null) 'on ${e.platform}',
                          ].join(' '),
                        ),
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}

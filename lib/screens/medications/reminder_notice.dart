import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers.dart';
import '../../services/notification_service.dart';

/// SRS 3.5: reminders are prompts and do not verify medication use, and the
/// app discloses when notifications are off or delivery can't be confirmed.
class ReminderNotice extends ConsumerWidget {
  const ReminderNotice({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a =
        ref.watch(notificationAvailabilityProvider).value ??
        NotificationAvailability.unsupported;
    final scheme = Theme.of(context).colorScheme;
    final off = a != NotificationAvailability.enabled;
    return Card(
      color: off ? scheme.tertiaryContainer : scheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              off
                  ? Icons.notifications_off_outlined
                  : Icons.notifications_active_outlined,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                '${availabilityMessage(a)} Reminders are prompts '
                'only: they do not confirm that a medication was taken.',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

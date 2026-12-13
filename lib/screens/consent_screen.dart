import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../providers.dart';
import '../widgets/form_helpers.dart';

/// SRS 3.1: explain data collection and use before collecting health info.
class ConsentScreen extends ConsumerStatefulWidget {
  const ConsentScreen({super.key});
  @override
  ConsumerState<ConsentScreen> createState() => _ConsentScreenState();
}

class _ConsentScreenState extends ConsumerState<ConsentScreen> {
  bool _agreed = false;
  bool _adult = false;
  bool _busy = false;

  Future<void> _accept() async {
    final user = ref.read(authStateProvider).value;
    if (user == null) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(profileRepositoryProvider)
          .acceptConsent(user.uid, currentConsentVersion);
    } catch (_) {
      if (mounted) showError(context, 'Could not save. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return NarrowPage(
      title: 'How your information is used',
      children: [
        const DataUseNotice(),
        CheckboxListTile(
          value: _adult,
          onChanged: (v) => setState(() => _adult = v ?? false),
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
          title: const Text(
            'I am 18 or older and this account is for my own records.',
          ),
          subtitle: const Text(
            'Accounts for children, or shared with family or caregivers, '
            'are not available yet.',
          ),
        ),
        CheckboxListTile(
          value: _agreed,
          onChanged: (v) => setState(() => _agreed = v ?? false),
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
          title: const Text(
            'I understand and agree to how my information '
            'is used.',
          ),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: _agreed && _adult && !_busy ? _accept : null,
          child: const Text('Continue'),
        ),
        TextButton(
          onPressed: () => ref.read(authServiceProvider).signOut(),
          child: const Text('Not now, sign out'),
        ),
      ],
    );
  }
}

/// The data-use notice, shown before first use and any time from Profile.
class DataUseNotice extends StatelessWidget {
  const DataUseNotice({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    Widget point(String title, String body) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(header: true, child: Text(title, style: text.titleMedium)),
          const SizedBox(height: 4),
          Text(body),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        point(
          'What we store',
          'The records, prescriptions, medications, reminders and '
              'measurements you choose to add, plus your profile settings.',
        ),
        point(
          'Why',
          'Only to show your information back to you, send the reminders '
              'you set up, and create exports you ask for.',
        ),
        point(
          'Who can see it',
          'Only you. Your information is encrypted in transit and at rest. '
              'Support staff access is limited and logged. Health content is '
              'never included in analytics or crash reports.',
        ),
        point(
          'Your control',
          'Under Profile, Your data, you can export your information, see '
              'the activity log (sign-ins, changes, files opened and exports) '
              'and delete your account at any time. Deleting your account is '
              'also how you withdraw this consent.',
        ),
        point(
          'What this app is not',
          'It does not diagnose, prescribe, or replace your healthcare '
              'professionals, and it is not an emergency service.',
        ),
      ],
    );
  }
}

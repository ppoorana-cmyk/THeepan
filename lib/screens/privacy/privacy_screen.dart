import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers.dart';
import '../../services/auth_service.dart';
import '../../widgets/form_helpers.dart';
import '../consent_screen.dart';

/// The data-use notice the user accepted, and how to withdraw (SRS 6:
/// clear consent and privacy controls).
class PrivacyScreen extends ConsumerWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(profileProvider).value;
    final at = p?.consentAcceptedAt;
    return NarrowPage(
      title: 'Privacy and data use',
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              at == null
                  ? 'You have not accepted the data-use notice yet.'
                  : 'You accepted version ${p!.consentVersion} of this notice '
                        'on ${DateFormat.yMMMd().add_jm().format(at.toLocal())}.',
            ),
          ),
        ),
        const SizedBox(height: 16),
        const DataUseNotice(),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => context.push('/export'),
          icon: const Icon(Icons.download_outlined),
          label: const Text('Export your information'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => context.push('/activity'),
          icon: const Icon(Icons.history),
          label: const Text('See the activity log'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => context.push('/delete-account'),
          icon: const Icon(Icons.delete_forever_outlined),
          label: const Text('Withdraw consent and delete account'),
        ),
      ],
    );
  }
}

/// Change password, after re-entering the current one (SRS 3.1).
class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key});
  @override
  ConsumerState<ChangePasswordScreen> createState() =>
      _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _again = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_current, _next, _again]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final uid = ref.read(authStateProvider).value?.uid;
    if (uid == null) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(authServiceProvider)
          .changePassword(_current.text, _next.text);
      await ref
          .read(activityRepositoryProvider)
          .record(uid, 'account.password_changed', const {});
      if (!mounted) return;
      showError(context, 'Password changed.');
      context.canPop() ? context.pop() : context.go('/profile');
    } catch (e) {
      if (mounted) showError(context, describeAuthError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return NarrowPage(
      title: 'Change password',
      children: [
        Form(
          key: _form,
          child: AutofillGroup(
            child: Column(
              children: [
                TextFormField(
                  controller: _current,
                  obscureText: true,
                  autofillHints: const [AutofillHints.password],
                  decoration: const InputDecoration(
                    labelText: 'Current password',
                  ),
                  validator: (v) => requiredField(v, 'current password'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _next,
                  obscureText: true,
                  autofillHints: const [AutofillHints.newPassword],
                  decoration: const InputDecoration(
                    labelText: 'New password',
                    helperText: 'At least 8 characters',
                  ),
                  validator: passwordField,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _again,
                  obscureText: true,
                  autofillHints: const [AutofillHints.newPassword],
                  decoration: const InputDecoration(
                    labelText: 'New password again',
                  ),
                  validator: (v) =>
                      v == _next.text ? null : 'The passwords do not match',
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: Text(_busy ? 'Saving…' : 'Change password'),
        ),
      ],
    );
  }
}

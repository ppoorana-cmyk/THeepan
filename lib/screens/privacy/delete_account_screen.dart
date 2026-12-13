import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers.dart';
import '../../services/auth_service.dart';
import '../../widgets/form_helpers.dart';

/// Account deletion with re-authentication (SRS 3.1, 3.8).
class DeleteAccountScreen extends ConsumerStatefulWidget {
  const DeleteAccountScreen({super.key});
  @override
  ConsumerState<DeleteAccountScreen> createState() =>
      _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends ConsumerState<DeleteAccountScreen> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  String? _error;

  static const _word = 'DELETE';

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    final user = ref.read(authStateProvider).value;
    if (user == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final auth = ref.read(authServiceProvider);
    try {
      await auth.reauthenticate(_password.text);
    } catch (e) {
      setState(() {
        _busy = false;
        _error = describeAuthError(e);
      });
      return;
    }
    try {
      await ref.read(accountDeletionProvider).deleteAccount(user.uid);
      if (mounted) context.go('/sign-in');
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error =
              'Your account could not be deleted. Nothing was removed if '
              'this keeps happening; please try again later.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ready =
        _password.text.isNotEmpty && _confirm.text.trim() == _word && !_busy;
    final scheme = Theme.of(context).colorScheme;
    return NarrowPage(
      title: 'Delete account',
      children: [
        Card(
          color: scheme.errorContainer,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'This permanently deletes your account and everything in it: '
              'records and uploaded files, eye prescriptions, medications, '
              'purchases, reminders, measurements, appointments and the '
              'activity log. It cannot be undone.',
              style: TextStyle(color: scheme.onErrorContainer),
            ),
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _busy ? null : () => context.push('/export'),
          icon: const Icon(Icons.download),
          label: const Text('Export a copy first'),
        ),
        const SizedBox(height: 24),
        TextField(
          controller: _password,
          obscureText: true,
          autofillHints: const [AutofillHints.password],
          decoration: const InputDecoration(
            labelText: 'Your password',
            helperText: 'For your security, enter your password again.',
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _confirm,
          decoration: const InputDecoration(
            labelText: 'Type DELETE to confirm',
          ),
          onChanged: (_) => setState(() {}),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Semantics(
              liveRegion: true,
              child: Text(_error!, style: TextStyle(color: scheme.error)),
            ),
          ),
        const SizedBox(height: 24),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: scheme.error,
            foregroundColor: scheme.onError,
          ),
          onPressed: ready ? _delete : null,
          child: Text(_busy ? 'Deleting…' : 'Delete my account'),
        ),
      ],
    );
  }
}

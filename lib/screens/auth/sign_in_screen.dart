import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../demo.dart';
import '../../providers.dart';
import '../../services/auth_service.dart';
import '../../widgets/form_helpers.dart';
import '../../widgets/session_timeout.dart';

class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});
  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final auth = ref.read(authServiceProvider);
      await auth.signIn(_email.text, _password.text);
      final uid = auth.currentUser?.uid;
      if (uid != null) {
        // Logging must never block signing in.
        ref
            .read(activityRepositoryProvider)
            .recordAccount(uid, 'account.signed_in')
            .ignore();
      }
      ref.read(signedOutForInactivityProvider.notifier).state = false;
    } catch (e) {
      if (mounted) showError(context, describeAuthError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return NarrowPage(
      title: 'Sign in',
      children: [
        Text(
          'My Health Records',
          style: Theme.of(context).textTheme.headlineMedium,
          textAlign: TextAlign.center,
        ),
        if (ref.watch(signedOutForInactivityProvider)) ...[
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            child: const Card(
              child: Padding(
                padding: EdgeInsets.all(12),
                child: Text(
                  'You were signed out after 15 minutes without activity, '
                  'to protect your information. Sign in again to continue.',
                ),
              ),
            ),
          ),
        ],
        if (kDemoMode) ...[
          const SizedBox(height: 12),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                'Demo mode: any email and password works. Nothing '
                'is saved, and data is cleared when you reload the page. '
                'Do not enter real health information.',
              ),
            ),
          ),
        ],
        const SizedBox(height: 24),
        Form(
          key: _form,
          child: AutofillGroup(
            child: Column(
              children: [
                TextFormField(
                  controller: _email,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    hintText: 'you@example.com',
                  ),
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  validator: emailField,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _password,
                  decoration: const InputDecoration(labelText: 'Password'),
                  obscureText: true,
                  autofillHints: const [AutofillHints.password],
                  validator: (v) => requiredField(v, 'password'),
                  onFieldSubmitted: (_) => _submit(),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(),
                )
              : const Text('Sign in'),
        ),
        TextButton(
          onPressed: () => context.push('/forgot-password'),
          child: const Text('Forgot password?'),
        ),
        TextButton(
          onPressed: () => context.push('/sign-up'),
          child: const Text('Create an account'),
        ),
      ],
    );
  }
}

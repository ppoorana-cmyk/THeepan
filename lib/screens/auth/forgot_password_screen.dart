import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers.dart';
import '../../services/auth_service.dart';
import '../../widgets/form_helpers.dart';

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});
  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  bool _sent = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    try {
      await ref.read(authServiceProvider).sendPasswordReset(_email.text);
    } catch (e) {
      // Do not reveal whether an account exists; only surface network errors.
      if (e.toString().contains('network')) {
        if (mounted) showError(context, describeAuthError(e));
        return;
      }
    }
    if (mounted) setState(() => _sent = true);
  }

  @override
  Widget build(BuildContext context) {
    return NarrowPage(
      title: 'Reset password',
      children: _sent
          ? const [
              Text(
                'If an account exists for that email, a reset link is on '
                'its way. Check your inbox and spam folder.',
              ),
            ]
          : [
              const Text(
                'Enter your email and we will send a link to reset '
                'your password.',
              ),
              const SizedBox(height: 16),
              Form(
                key: _form,
                child: TextFormField(
                  controller: _email,
                  decoration: const InputDecoration(labelText: 'Email'),
                  keyboardType: TextInputType.emailAddress,
                  validator: emailField,
                  onFieldSubmitted: (_) => _submit(),
                ),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _submit,
                child: const Text('Send reset link'),
              ),
            ],
    );
  }
}

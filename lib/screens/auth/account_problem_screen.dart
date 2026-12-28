import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers.dart';

/// Shown when the signed-in user's profile can't be loaded, so they are not
/// left waiting on the sign-in screen.
class AccountProblemScreen extends ConsumerWidget {
  const AccountProblemScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Could not load your account')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Text(
              'You are signed in, but your information could not be loaded. '
              'Check your internet connection and try again. If this keeps '
              'happening, the service may be set up incorrectly; please '
              'contact support.',
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () => ref.invalidate(profileProvider),
              child: const Text('Try again'),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => ref.read(authServiceProvider).signOut(),
              child: const Text('Sign out'),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';

String? requiredField(String? v, String label) =>
    (v == null || v.trim().isEmpty) ? 'Enter your $label' : null;

String? emailField(String? v) {
  if (v == null || v.trim().isEmpty) return 'Enter your email';
  final ok = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim());
  return ok ? null : 'That email address does not look right';
}

String? passwordField(String? v) {
  if (v == null || v.length < 8) return 'Use at least 8 characters';
  return null;
}

void showError(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Centered, width-limited layout used by auth and onboarding screens so they
/// read well on phones and on the web.
class NarrowPage extends StatelessWidget {
  const NarrowPage({super.key, required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A stored calendar date (saved as UTC midnight) as a local date for a date
/// picker or form. Converting with toLocal() would move it to the evening
/// before in time zones west of UTC, such as Eastern time.
DateTime localCalendarDay(DateTime stored) =>
    DateTime(stored.year, stored.month, stored.day);

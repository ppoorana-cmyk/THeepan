import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../content/wellness_articles.dart';
import '../../models/user_profile.dart';
import '../../providers.dart';
import '../../widgets/form_helpers.dart';
import 'wellness_screen.dart';

/// One article, with its audience, sources, dates and limits (SRS 3.7, 5).
class WellnessArticleScreen extends ConsumerWidget {
  const WellnessArticleScreen({super.key, required this.id});
  final String id;

  Future<void> _report(BuildContext context, WidgetRef ref) async {
    final message = await showDialog<String>(
      context: context,
      builder: (_) => const _ReportDialog(),
    );
    final uid = ref.read(authStateProvider).value?.uid;
    if (message == null || message.isEmpty || uid == null) return;
    await ref
        .read(activityRepositoryProvider)
        .reportContent(uid, articleId: id, message: message);
    if (context.mounted) {
      showError(context, 'Thanks. Your report was saved for review.');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = wellnessArticles.where((a) => a.id == id).firstOrNull;
    if (a == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Article')),
        body: const Center(child: Text('This article is no longer available.')),
      );
    }
    final theme = Theme.of(context);
    final prefs =
        ref.watch(profileProvider).value?.wellness ?? const WellnessPrefs();
    final mine = prefs.personalize
        ? a.relevantConsiderations.intersection(prefs.considerations)
        : const <HealthConsideration>{};
    final dietNote = prefs.personalize ? a.dietNotes[prefs.diet] : null;
    final day = DateFormat.yMMMd();

    Widget heading(String t) => Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 6),
      child: Semantics(
        header: true,
        child: Text(t, style: theme.textTheme.titleMedium),
      ),
    );
    Widget bullet(String t) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const ExcludeSemantics(child: Text('•  ')),
          Expanded(child: Text(t)),
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(title: Text(a.topic.label)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Semantics(
                header: true,
                child: Text(a.title, style: theme.textTheme.headlineSmall),
              ),
              const SizedBox(height: 4),
              Text('For: ${a.audience}', style: theme.textTheme.bodySmall),
              const SizedBox(height: 12),
              const WellnessDisclaimer(),
              if (mine.isNotEmpty)
                Card(
                  color: theme.colorScheme.tertiaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      'You noted: ${mine.map((c) => c.label.toLowerCase()).join('; ')}. '
                      'Check with your healthcare professional before acting '
                      'on this general information.',
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              Text(a.summary, style: theme.textTheme.bodyLarge),
              heading('Key points'),
              for (final p in a.points) bullet(p),
              if (dietNote != null) ...[
                heading('For a ${prefs.diet.label.toLowerCase()} diet'),
                Text(dietNote),
              ],
              heading('Talk to a healthcare professional if'),
              for (final p in a.seeAProfessional) bullet(p),
              heading('Sources'),
              for (final s in a.sources)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.open_in_new),
                  title: Text(s.name),
                  subtitle: Text(Uri.parse(s.url).host),
                  onTap: () => launchUrl(
                    Uri.parse(s.url),
                    mode: LaunchMode.externalApplication,
                  ),
                ),
              const SizedBox(height: 8),
              Text(
                'Written ${day.format(a.writtenOn)}. '
                '${a.reviewedOn == null ? 'Not yet clinically reviewed.' : 'Reviewed ${day.format(a.reviewedOn!)}.'} '
                'This summary is in our own words; the sources have the full '
                'guidance.',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => _report(context, ref),
                  icon: const Icon(Icons.flag_outlined),
                  label: const Text('Report a problem with this article'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReportDialog extends StatefulWidget {
  const _ReportDialog();
  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Report a problem'),
    content: TextField(
      controller: _text,
      maxLines: 4,
      decoration: const InputDecoration(
        labelText: 'What looks wrong or out of date?',
        helperText: "Don't include personal health details.",
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _text.text.trim()),
        child: const Text('Send'),
      ),
    ],
  );
}

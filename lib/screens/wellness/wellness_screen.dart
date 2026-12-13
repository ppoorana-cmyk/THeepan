import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../content/wellness_articles.dart';
import '../../models/user_profile.dart';
import '../../providers.dart';

/// List of general wellness articles (SRS 3.7).
class WellnessScreen extends ConsumerStatefulWidget {
  const WellnessScreen({super.key});
  @override
  ConsumerState<WellnessScreen> createState() => _WellnessScreenState();
}

class _WellnessScreenState extends ConsumerState<WellnessScreen> {
  WellnessTopic? _topic;

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (final a in wellnessArticles)
        if (_topic == null || a.topic == _topic) a,
    ];
    final prefs =
        ref.watch(profileProvider).value?.wellness ?? const WellnessPrefs();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Wellness information'),
        actions: [
          IconButton(
            tooltip: 'Wellness preferences',
            icon: const Icon(Icons.tune),
            onPressed: () => context.push('/wellness/preferences'),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const WellnessDisclaimer(),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('All topics'),
                    selected: _topic == null,
                    onSelected: (_) => setState(() => _topic = null),
                  ),
                  for (final t in WellnessTopic.values)
                    ChoiceChip(
                      label: Text(t.label),
                      selected: _topic == t,
                      onSelected: (_) => setState(() => _topic = t),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              for (final a in shown)
                Card(
                  child: ListTile(
                    title: Text(a.title),
                    subtitle: Text(
                      '${a.topic.label} · For: ${a.audience}\n${a.summary}',
                    ),
                    isThreeLine: true,
                    onTap: () => context.push('/wellness/${a.id}'),
                  ),
                ),
              const SizedBox(height: 8),
              Text(
                prefs.personalize
                    ? 'Personal notes are on. Change them in preferences.'
                    : 'Personal notes are off. Articles show the same for '
                          'everyone.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The limits of the content, shown on the list and every article.
class WellnessDisclaimer extends StatelessWidget {
  const WellnessDisclaimer({super.key});
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: scheme.secondaryContainer,
      child: const Padding(
        padding: EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.info_outline),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'General information from public-health sources, not '
                'medical advice or a personal plan. Talk to a qualified '
                'healthcare professional about decisions for your own '
                'health. In an emergency, call your local emergency number.',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

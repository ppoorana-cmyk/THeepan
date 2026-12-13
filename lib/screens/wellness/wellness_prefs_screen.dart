import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/user_profile.dart';
import '../../providers.dart';
import '../../widgets/form_helpers.dart';

/// Optional preferences for wellness articles (SRS 3.7, 7). Off by default.
class WellnessPrefsScreen extends ConsumerStatefulWidget {
  const WellnessPrefsScreen({super.key});
  @override
  ConsumerState<WellnessPrefsScreen> createState() =>
      _WellnessPrefsScreenState();
}

class _WellnessPrefsScreenState extends ConsumerState<WellnessPrefsScreen> {
  WellnessPrefs? _p;

  Future<void> _save() async {
    final uid = ref.read(authStateProvider).value?.uid;
    if (uid == null || _p == null) return;
    try {
      await ref.read(profileRepositoryProvider).saveWellnessPrefs(uid, _p!);
    } catch (_) {
      if (mounted) showError(context, 'Could not save. Please try again.');
      return;
    }
    if (!mounted) return;
    context.canPop() ? context.pop() : context.go('/wellness');
  }

  @override
  Widget build(BuildContext context) {
    final p = _p ??=
        ref.watch(profileProvider).value?.wellness ?? const WellnessPrefs();
    void set(WellnessPrefs n) => setState(() => _p = n);
    return NarrowPage(
      title: 'Wellness preferences',
      children: [
        const Text(
          'These are optional. They only add notes to articles, such as '
          'when to check with a professional first. They never change your '
          'records or reminders.',
        ),
        const SizedBox(height: 12),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Show personal notes on articles'),
          value: p.personalize,
          onChanged: (v) => set(
            WellnessPrefs(
              personalize: v,
              diet: p.diet,
              considerations: p.considerations,
            ),
          ),
        ),
        if (p.personalize) ...[
          const SizedBox(height: 8),
          DropdownButtonFormField<DietPattern>(
            initialValue: p.diet,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Eating pattern'),
            items: [
              for (final d in DietPattern.values)
                DropdownMenuItem(value: d, child: Text(d.label)),
            ],
            onChanged: (d) => set(
              WellnessPrefs(
                personalize: true,
                diet: d!,
                considerations: p.considerations,
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text('Anything that applies to you:'),
          for (final c in HealthConsideration.values)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(c.label),
              value: p.considerations.contains(c),
              onChanged: (v) => set(
                WellnessPrefs(
                  personalize: true,
                  diet: p.diet,
                  considerations: v!
                      ? {...p.considerations, c}
                      : ({...p.considerations}..remove(c)),
                ),
              ),
            ),
        ],
        const SizedBox(height: 24),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}

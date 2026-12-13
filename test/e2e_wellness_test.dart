import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:personal_health_records/content/wellness_articles.dart';
import 'package:personal_health_records/models/user_profile.dart';
import 'package:personal_health_records/providers.dart';

import 'helpers.dart';

void main() {
  test('every article has an audience, sources and limits', () {
    final ids = <String>{};
    for (final a in wellnessArticles) {
      expect(ids.add(a.id), isTrue, reason: 'duplicate id ${a.id}');
      expect(a.audience, isNotEmpty);
      expect(a.sources, isNotEmpty);
      expect(a.seeAProfessional, isNotEmpty);
      for (final s in a.sources) {
        expect(Uri.parse(s.url).scheme, 'https');
      }
      // No supplement or treatment recommendations (SRS 3.7).
      final text = [a.summary, ...a.points].join(' ').toLowerCase();
      expect(text, isNot(contains('take a supplement')));
      expect(text, isNot(contains('cure')));
    }
  });

  test('wellness preferences round trip and default off', () {
    const off = WellnessPrefs();
    expect(off.personalize, isFalse);
    final p = WellnessPrefs.fromMap(
      const WellnessPrefs(
        personalize: true,
        diet: DietPattern.vegan,
        considerations: {HealthConsideration.allergies},
      ).toMap(),
    );
    expect(p.personalize, isTrue);
    expect(p.diet, DietPattern.vegan);
    expect(p.considerations, {HealthConsideration.allergies});
  });

  testWidgets('wellness: browse, read, personalise, report', (tester) async {
    final c = await pumpApp(tester);
    await go(tester, c, '/');
    await tapVisible(tester, find.text('Wellness information'));
    expect(find.textContaining('not medical advice'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('Personal notes are off'),
      200,
    );
    expect(find.textContaining('Personal notes are off'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Eating'), -200);

    await tapVisible(tester, find.text('Eating'));
    expect(find.text('Everyday healthy eating'), findsOneWidget);
    expect(find.text('Sleep habits'), findsNothing);
    await tapVisible(tester, find.text('Everyday healthy eating'));
    expect(find.text('For: Adults'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('Not yet clinically reviewed'),
      200,
    );
    expect(find.textContaining("Canada's Food Guide"), findsWidgets);
    expect(find.textContaining('You noted'), findsNothing);
    expect(find.text('For a vegan diet'), findsNothing);

    // Turn on personal notes.
    await go(tester, c, '/wellness/preferences');
    await tapVisible(tester, find.text('Show personal notes on articles'));
    await tapVisible(tester, find.text('No preference'));
    await tester.tap(find.text('Vegan').last);
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Food allergies or intolerances'));
    await tapVisible(tester, find.widgetWithText(FilledButton, 'Save'));
    final saved = c.read(profileProvider).value;
    expect(saved!.wellness.diet, DietPattern.vegan);

    await go(tester, c, '/wellness/eating-variety');
    expect(find.textContaining('You noted: food allergies'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('For a vegan diet'), 200);
    expect(find.text('For a vegan diet'), findsOneWidget);

    // Report a problem.
    await tester.scrollUntilVisible(
      find.text('Report a problem with this article'),
      200,
    );
    await tapVisible(tester, find.text('Report a problem with this article'));
    await tester.enterText(find.byType(TextField).last, 'Link is broken');
    await tapVisible(tester, find.widgetWithText(FilledButton, 'Send'));
    expect(find.textContaining('saved for review'), findsOneWidget);
    await go(tester, c, '/activity');
    expect(
      find.text('Reported a problem with a wellness article'),
      findsOneWidget,
    );
  });

  testWidgets('new readings use the profile units', (tester) async {
    final c = await pumpApp(tester);
    final repo = c.read(profileRepositoryProvider);
    final current = c.read(profileProvider).value!;
    await repo.save(current.copyWith(unitSystem: UnitSystem.imperial));
    await go(tester, c, '/measurements/new?type=weight');
    expect(find.text('lb'), findsWidgets);
    final seg = tester.widget<SegmentedButton<String>>(
      find.byType(SegmentedButton<String>),
    );
    expect(seg.selected, {'lb'});
  });
}

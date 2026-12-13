/// General wellness information (SRS 3.7, 5).
///
/// Each article is a short plain-language summary written for this app,
/// with links to the public-health source it summarizes. Articles are general
/// education for adults, never a personal plan, and they never recommend
/// supplements or restrictive diets as treatment.
///
/// Before launch every article must be checked by a qualified reviewer
/// (SRS 5). Until then [reviewedOn] is null and the app shows "Not yet
/// clinically reviewed". To correct or remove an article, edit this file;
/// users can flag problems from the article screen.
library;

import '../models/user_profile.dart';

class Source {
  const Source(this.name, this.url);
  final String name;
  final String url;
}

enum WellnessTopic {
  activity('Activity'),
  eating('Eating'),
  sleep('Sleep'),
  measurements('Measuring at home'),
  eyes('Eye health');

  const WellnessTopic(this.label);
  final String label;
}

class WellnessArticle {
  const WellnessArticle({
    required this.id,
    required this.title,
    required this.topic,
    required this.audience,
    required this.summary,
    required this.points,
    required this.seeAProfessional,
    required this.sources,
    required this.writtenOn,
    this.reviewedOn,
    this.relevantConsiderations = const {},
    this.dietNotes = const {},
  });

  final String id;
  final String title;
  final WellnessTopic topic;

  /// Who the information is written for.
  final String audience;
  final String summary;
  final List<String> points;

  /// When to check with a healthcare professional before acting on it.
  final List<String> seeAProfessional;
  final List<Source> sources;
  final DateTime writtenOn;

  /// Date a qualified reviewer approved it; null until reviewed.
  final DateTime? reviewedOn;

  /// Considerations that make this article a "check with a professional
  /// first" for a user who has them (only shown if they opt in).
  final Set<HealthConsideration> relevantConsiderations;

  /// Extra notes for users who chose an eating pattern.
  final Map<DietPattern, String> dietNotes;
}

final _written = DateTime.utc(2026, 12, 13);

final wellnessArticles = <WellnessArticle>[
  WellnessArticle(
    id: 'activity-adults',
    title: 'Moving more during the week',
    topic: WellnessTopic.activity,
    audience: 'Adults aged 18 to 64',
    summary:
        'Public-health guidelines in Canada and the US suggest adults build '
        'up regular physical activity across the week and spend less time '
        'sitting. Any amount is better than none.',
    points: [
      'Both guidelines suggest about 150 minutes a week of moderate to '
          'vigorous aerobic activity, such as brisk walking or cycling. It '
          'can be spread across the week in shorter sessions.',
      'They also suggest muscle-strengthening activities at least two days '
          'a week.',
      "Canada's 24-hour guidelines add limiting sedentary time and getting "
          'enough sleep as part of the whole day.',
      'If you are just starting, small increases are a reasonable first '
          'step.',
    ],
    seeAProfessional: [
      'You have a heart, lung, joint or other long-term condition.',
      'You are pregnant or recently gave birth.',
      'You get chest pain, dizziness or unusual shortness of breath when '
          'active. If symptoms are severe, call emergency services.',
    ],
    sources: [
      Source(
        'CDC: Adult activity, an overview',
        'https://www.cdc.gov/physical-activity-basics/guidelines/adults.html',
      ),
      Source(
        'Canadian 24-Hour Movement Guidelines: Adults 18–64',
        'https://24h.csepguidelines.ca/guidelines/adults-18-64/',
      ),
    ],
    writtenOn: _written,
    relevantConsiderations: {
      HealthConsideration.pregnancy,
      HealthConsideration.chronicCondition,
      HealthConsideration.prescribedDiet,
    },
  ),
  WellnessArticle(
    id: 'eating-variety',
    title: 'Everyday healthy eating',
    topic: WellnessTopic.eating,
    audience: 'Adults',
    summary:
        "Canada's food guide describes healthy eating as a pattern over "
        'time, not single foods. It is general guidance and not a diet for '
        'any condition.',
    points: [
      'Fill much of your plate with vegetables and fruits.',
      'Choose whole-grain foods more often.',
      'Eat protein foods, and choose plant-based protein foods more often.',
      'Make water your drink of choice.',
      'Limit highly processed foods, and read food labels.',
      'Cooking more often and eating with others are also part of healthy '
          'eating habits.',
    ],
    seeAProfessional: [
      'You have food allergies or intolerances.',
      'You are pregnant or breastfeeding.',
      'You have a condition such as diabetes or kidney disease, or a '
          'professional has given you a specific diet.',
      'You are thinking about cutting out food groups or taking '
          'supplements. Ask a doctor, pharmacist or registered dietitian.',
    ],
    sources: [
      Source(
        "Canada's Food Guide: Healthy eating recommendations",
        'https://food-guide.canada.ca/en/healthy-eating-recommendations/',
      ),
      Source(
        "Canada's Food Guide: Healthy eating for adults",
        'https://food-guide.canada.ca/en/tips-for-healthy-eating/adults/',
      ),
    ],
    writtenOn: _written,
    relevantConsiderations: {
      HealthConsideration.allergies,
      HealthConsideration.pregnancy,
      HealthConsideration.chronicCondition,
      HealthConsideration.prescribedDiet,
    },
    dietNotes: {
      DietPattern.vegetarian:
          'The food guide already encourages plant-based protein foods such '
          'as beans, lentils, tofu, nuts and seeds.',
      DietPattern.vegan:
          'Plant-based protein foods fit this guidance. A registered '
          'dietitian can help you plan for nutrients that can be harder to '
          'get on a vegan diet.',
      DietPattern.halal:
          'The general pattern (vegetables and fruits, whole grains, protein '
          'foods, water) can be followed with halal foods.',
      DietPattern.kosher:
          'The general pattern (vegetables and fruits, whole grains, protein '
          'foods, water) can be followed with kosher foods.',
    },
  ),
  WellnessArticle(
    id: 'sleep-habits',
    title: 'Sleep habits',
    topic: WellnessTopic.sleep,
    audience: 'Adults',
    summary:
        'Regular, good-quality sleep supports overall health. Habits around '
        'bedtime can make a difference.',
    points: [
      'Most adults need at least 7 hours of sleep a night.',
      'Going to bed and getting up at about the same time each day helps.',
      'A dark, quiet, comfortable room and less screen time before bed can '
          'help.',
      'Caffeine, alcohol and large meals late in the day can affect sleep.',
    ],
    seeAProfessional: [
      'Trouble sleeping lasts for weeks or affects your days.',
      'Someone notices loud snoring or pauses in your breathing.',
      'You often feel very sleepy during the day, especially while driving.',
    ],
    sources: [
      Source(
        'MedlinePlus: Healthy sleep',
        'https://medlineplus.gov/healthysleep.html',
      ),
      Source(
        'MedlinePlus: Changing your sleep habits',
        'https://medlineplus.gov/ency/patientinstructions/000757.htm',
      ),
    ],
    writtenOn: _written,
    relevantConsiderations: {HealthConsideration.chronicCondition},
  ),
  WellnessArticle(
    id: 'bp-at-home',
    title: 'Taking your blood pressure at home',
    topic: WellnessTopic.measurements,
    audience: 'Adults who use a home blood pressure monitor',
    summary:
        'Home readings are most useful when they are taken the same way each '
        'time and shared with your healthcare professional. This app '
        'records them; it does not interpret them.',
    points: [
      'Use a validated upper-arm monitor with the right cuff size.',
      'Avoid caffeine, smoking and exercise for about 30 minutes before.',
      'Sit quietly for about 5 minutes with your back supported, feet flat '
          'and your arm resting at heart level.',
      'Take readings at about the same times each day and record each one, '
          'for example in Measurements.',
      'Bring your readings, or an export, to your appointments.',
    ],
    seeAProfessional: [
      'Your readings are different from what your professional expects, or '
          'you are unsure what they mean.',
      'Never start, stop or change a medication because of a home reading '
          'without talking to your prescriber.',
      'You have a very high reading with symptoms such as chest pain, '
          'severe headache, confusion or trouble speaking: call emergency '
          'services.',
    ],
    sources: [
      Source(
        'MedlinePlus: Blood pressure measurement',
        'https://medlineplus.gov/ency/article/007490.htm',
      ),
      Source(
        'MedlinePlus: Blood pressure monitors for home',
        'https://medlineplus.gov/ency/article/007482.htm',
      ),
    ],
    writtenOn: _written,
  ),
  WellnessArticle(
    id: 'eye-care',
    title: 'Taking care of your eyes',
    topic: WellnessTopic.eyes,
    audience: 'Adults',
    summary:
        'Regular eye exams and a few everyday habits help protect your '
        'vision.',
    points: [
      'Have your eyes checked regularly, as often as your eye care '
          'professional suggests.',
      'Wear sunglasses that block UV light, and protective eyewear for '
          'sports or work hazards.',
      'Give your eyes breaks from screens, for example by looking at '
          'something far away every 20 minutes.',
      'If you wear contact lenses, follow the cleaning and replacement '
          'instructions.',
      'Keep your eye prescriptions in Vision history so you can compare '
          'them over time.',
    ],
    seeAProfessional: [
      'You notice sudden changes in vision, eye pain, flashes of light or '
          'new floaters. Seek care right away.',
      'You have diabetes or a family history of eye disease. Ask how often '
          'you should be checked.',
    ],
    sources: [
      Source(
        'CDC: Taking care of your eyes',
        'https://www.cdc.gov/vision-health/prevention/taking-care-of-your-eyes.html',
      ),
    ],
    writtenOn: _written,
    relevantConsiderations: {HealthConsideration.chronicCondition},
  ),
];

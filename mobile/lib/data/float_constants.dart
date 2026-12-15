import '../models/float_models.dart';

const List<String> icebreakerOptions = [
  'Morning Person vs Night Owl',
  'Sweets vs Savory',
  'Plot Twist vs Happy Ending',
  'Window Seat vs Aisle Seat',
  'City Walk vs Mountain Trail',
  'Vinyl Records vs Live Concerts',
  'Cook Together vs Takeout',
  'Spontaneous Trip vs Itinerary',
  'Coffee First vs Matcha First',
  'Dogs vs Cats',
  'Deep Talks vs Banter First',
  'Museums vs Arcade Bars',
  'Xitsonga or Jazz',
];

class UnlockQuizQuestion {
  final String id;
  final String question;
  final List<String> options;

  const UnlockQuizQuestion({
    required this.id,
    required this.question,
    required this.options,
  });
}

const List<UnlockQuizQuestion> unlockQuizQuestions = [
  UnlockQuizQuestion(
    id: 'q1',
    question: 'Ideal Sunday morning pace?',
    options: [
      'Slow coffee & zero alarms',
      'Farmers market & long walk',
      'Cooking brunch together',
    ],
  ),
  UnlockQuizQuestion(
    id: 'q2',
    question: 'When plans fall apart last minute, you…',
    options: [
      'Find a hole-in-the-wall spot nearby',
      'Turn it into a cozy night in',
      'Laugh and improvise a detour',
    ],
  ),
  UnlockQuizQuestion(
    id: 'q3',
    question: 'Best first-date green flag?',
    options: [
      'Curiosity & follow-up questions',
      'Dry humor & zero phone-checking',
      'Punctuality & warm energy',
    ],
  ),
];

const List<String> lastLookIcebreakers = [
  "Before our window closes — what's the best meal you've had in the last month?",
  'One last float before midnight: coffee walk this week or spontaneous gallery detour?',
  "I didn't want this balloon to drift away without asking: what's your current obsession?",
];

const List<AIScenarioQuestion> fallbackCompatibilityScenarios = [
  AIScenarioQuestion(
    id: 'ai_q1',
    scenario:
        'A planned weekend getaway gets rained out at the last minute. How do you salvage the trip?',
    options: [
      'Turn the hotel/Airbnb into a cozy movie & takeout marathon',
      'Grab umbrellas and explore local cafes, bookstores & museums anyway',
      'Pivot immediately and drive toward wherever the forecast is clear',
    ],
  ),
  AIScenarioQuestion(
    id: 'ai_q2',
    scenario:
        'You and your partner disagree on how to spend a rare free Friday night after a stressful week. What wins?',
    options: [
      'Quiet night in cooking together with phones on airplane mode',
      'Dress up, try a brand-new restaurant, and let the night unfold',
      'Split the evening: low-key dinner first, then one spontaneous stop',
    ],
  ),
  AIScenarioQuestion(
    id: 'ai_q3',
    scenario:
        'Six months into dating, what small everyday gesture makes you feel most chosen?',
    options: [
      'Remembering tiny details from a passing conversation weeks ago',
      'Undivided presence and thoughtful check-ins during busy days',
      'Planning surprise micro-dates without needing a special occasion',
    ],
  ),
];

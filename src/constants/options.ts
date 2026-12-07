export const STORAGE_KEY = 'float_app_db_v4';
export const AUTH_STORAGE_KEY = 'float_app_auth_v4';

export const ICEBREAKER_OPTIONS: string[] = [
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
];

export interface UnlockQuizQuestion {
  id: string;
  question: string;
  options: string[];
}

export const UNLOCK_QUIZ_QUESTIONS: UnlockQuizQuestion[] = [
  {
    id: 'q1',
    question: 'Ideal Sunday morning pace?',
    options: [
      'Slow coffee & zero alarms',
      'Farmers market & long walk',
      'Cooking brunch together',
    ],
  },
  {
    id: 'q2',
    question: 'When plans fall apart last minute, you…',
    options: [
      'Find a hole-in-the-wall spot nearby',
      'Turn it into a cozy night in',
      'Laugh and improvise a detour',
    ],
  },
  {
    id: 'q3',
    question: 'Best first-date green flag?',
    options: [
      'Curiosity & follow-up questions',
      'Dry humor & zero phone-checking',
      'Punctuality & warm energy',
    ],
  },
];

export const LAST_LOOK_ICEBREAKERS: string[] = [
  "Before our window closes — what's the best meal you've had in the last month?",
  'One last float before midnight: coffee walk this week or spontaneous gallery detour?',
  "I didn't want this balloon to drift away without asking: what's your current obsession?",
];

export const FALLBACK_COMPATIBILITY_SCENARIOS = [
  {
    id: 'ai_q1',
    scenario:
      'A planned weekend getaway gets rained out at the last minute. How do you salvage the trip?',
    options: [
      'Turn the hotel/Airbnb into a cozy movie & takeout marathon',
      'Grab umbrellas and explore local cafes, bookstores & museums anyway',
      'Pivot immediately and drive toward wherever the forecast is clear',
    ],
  },
  {
    id: 'ai_q2',
    scenario:
      'You and your partner disagree on how to spend a rare free Friday night after a stressful week. What wins?',
    options: [
      'Quiet night in cooking together with phones on airplane mode',
      'Dress up, try a brand-new restaurant, and let the night unfold',
      'Split the evening: low-key dinner first, then one spontaneous stop',
    ],
  },
  {
    id: 'ai_q3',
    scenario:
      'Six months into dating, what small everyday gesture makes you feel most chosen?',
    options: [
      'Remembering tiny details from a passing conversation weeks ago',
      'Undivided presence and thoughtful check-ins during busy days',
      'Planning surprise micro-dates without needing a special occasion',
    ],
  },
];

export const POP_PARTICLES = [
  { tx: '-88px', ty: '-72px', color: '#FF4D2D', size: 12 },
  { tx: '92px', ty: '-64px', color: '#0F172A', size: 10 },
  { tx: '-74px', ty: '78px', color: '#F59E0B', size: 11 },
  { tx: '84px', ty: '82px', color: '#FF4D2D', size: 13 },
  { tx: '0px', ty: '-105px', color: '#0F172A', size: 9 },
  { tx: '-110px', ty: '6px', color: '#FF4D2D', size: 11 },
  { tx: '108px', ty: '-8px', color: '#F59E0B', size: 10 },
  { tx: '12px', ty: '102px', color: '#0F172A', size: 12 },
];

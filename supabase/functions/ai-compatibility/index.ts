import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';
import { corsHeaders } from '../_shared/cors.ts';

interface ScenarioItem {
  scenario: string;
  options: [string, string, string];
}

const CURATED_SCENARIO_BANK: ScenarioItem[] = [
  {
    scenario:
      'A planned weekend getaway gets rained out at the last minute. How do you salvage the trip?',
    options: [
      'Turn the hotel/Airbnb into a cozy movie & takeout marathon',
      'Grab umbrellas and explore local cafes, bookstores & museums anyway',
      'Pivot immediately and drive toward wherever the forecast is clear',
    ],
  },
  {
    scenario:
      'You and your partner disagree on how to spend a rare free Friday night after a stressful week. What wins?',
    options: [
      'Quiet night in cooking together with phones on airplane mode',
      'Dress up, try a brand-new restaurant, and let the night unfold',
      'Split the evening: low-key dinner first, then one spontaneous stop',
    ],
  },
  {
    scenario:
      'Six months into dating, what small everyday gesture makes you feel most chosen?',
    options: [
      'Remembering tiny details from a passing conversation weeks ago',
      'Undivided presence and thoughtful check-ins during busy days',
      'Planning surprise micro-dates without needing a special occasion',
    ],
  },
  {
    scenario:
      'Your partner gets an exciting job opportunity in a new city 2 hours away. What is your first instinct?',
    options: [
      'Talk openly about timelines and try long-distance with scheduled visits',
      'Start exploring how to relocate together if the relationship is solid',
      'Take it one month at a time and test weekend commuting first',
    ],
  },
  {
    scenario:
      'During a tense disagreement, what communication style helps you reconnect fastest?',
    options: [
      'Talk it through immediately until we both feel heard',
      'Take a 20-minute breather to cool down, then revisit calmly',
      'Go for a walk side-by-side so the conversation feels less confrontational',
    ],
  },
  {
    scenario:
      'You are planning your very first vacation together after a few months of dating. What is the vibe?',
    options: [
      'Structured itinerary with top restaurants and must-see spots booked',
      'Pick a walkable neighborhood and wing every single day',
      'Mix one anchor activity per day with plenty of slow morning freedom',
    ],
  },
  {
    scenario:
      'How do you prefer to handle finances and splitting bills in early dating?',
    options: [
      'Take turns picking up the tab naturally without keeping a strict tally',
      'Split down the middle on casual outings and treat each other on milestones',
      'Whoever suggests and plans the date covers it',
    ],
  },
  {
    scenario:
      'Sunday evening hits and a busy week is ahead. How do you recharge together?',
    options: [
      'Meal prep, playlists on, and early bedtime',
      'One last sunset walk and takeout from a neighborhood favorite',
      'Do our own solo hobbies side-by-side in comfortable silence',
    ],
  },
  {
    scenario:
      'Your friend group invites you both to a huge party on the night you planned a quiet dinner. What happens?',
    options: [
      'Keep the quiet dinner — protecting 1-on-1 plans comes first',
      'Do a quick early dinner, then pop into the party for an hour',
      'Reschedule dinner to tomorrow and lean into the spontaneous night out',
    ],
  },
];

function selectVariedCuratedScenarios(matchId: string, salt = 0) {
  let hash = salt;
  for (let i = 0; i < matchId.length; i++) {
    hash = (hash * 31 + matchId.charCodeAt(i)) >>> 0;
  }
  const chosen: Array<{ id: string; scenario: string; options: string[] }> = [];
  for (let i = 0; i < 3; i++) {
    const idx = (hash + i * 3) % CURATED_SCENARIO_BANK.length;
    const item = CURATED_SCENARIO_BANK[idx];
    chosen.push({
      id: `ai_curated_${Date.now()}_${i}`,
      scenario: item.scenario,
      options: [...item.options],
    });
  }
  return chosen;
}

function extractJsonArray(rawText: string): unknown {
  const cleaned = rawText
    .trim()
    .replace(/^```(?:json)?\s*/i, '')
    .replace(/```\s*$/i, '')
    .trim();
  return JSON.parse(cleaned);
}

async function callGeminiModel(
  model: string,
  apiKey: string,
  prompt: string
): Promise<Array<{ id: string; scenario: string; options: string[] }> | null> {
  const res = await fetch(
    `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent?key=${encodeURIComponent(apiKey)}`,
    {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        contents: [{ parts: [{ text: prompt }] }],
        generationConfig: {
          temperature: 0.9,
          responseMimeType: 'application/json',
          responseSchema: {
            type: 'ARRAY',
            items: {
              type: 'OBJECT',
              properties: {
                scenario: { type: 'STRING' },
                options: { type: 'ARRAY', items: { type: 'STRING' } },
              },
              required: ['scenario', 'options'],
            },
          },
        },
      }),
    }
  );

  if (!res.ok) {
    console.warn(`Gemini ${model} returned status ${res.status}`);
    return null;
  }

  const result = await res.json();
  const rawText = result?.candidates?.[0]?.content?.parts?.[0]?.text;
  if (typeof rawText !== 'string' || !rawText.trim()) return null;

  const parsed = extractJsonArray(rawText);
  if (!Array.isArray(parsed) || parsed.length < 3) return null;

  const valid = parsed.slice(0, 3).map((q: { scenario?: unknown; options?: unknown }, idx: number) => {
    const scenario = typeof q.scenario === 'string' && q.scenario.trim() ? q.scenario.trim() : null;
    const opts = Array.isArray(q.options)
      ? q.options.filter((o): o is string => typeof o === 'string' && o.trim().length > 0).slice(0, 3)
      : [];
    if (!scenario || opts.length < 3) return null;
    return {
      id: `ai_q_${Date.now()}_${idx}`,
      scenario,
      options: opts,
    };
  });

  if (valid.some((item) => item === null)) return null;
  return valid as Array<{ id: string; scenario: string; options: string[] }>;
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }

  try {
    const supabaseUrl = Deno.env.get('SUPABASE_URL')!;
    const supabaseAnonKey = Deno.env.get('SUPABASE_ANON_KEY')!;
    const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
    const geminiApiKey = (Deno.env.get('GEMINI_API_KEY') || '').trim();

    const authHeader = req.headers.get('Authorization') ?? '';
    const userClient = createClient(supabaseUrl, supabaseAnonKey, {
      global: { headers: { Authorization: authHeader } },
    });
    const {
      data: { user },
      error: authErr,
    } = await userClient.auth.getUser();

    if (authErr || !user) {
      return new Response(JSON.stringify({ error: 'Unauthorized' }), {
        status: 401,
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      });
    }

    const { matchId, forceRegenerate = false } = await req.json();
    if (!matchId) {
      return new Response(JSON.stringify({ error: 'matchId is required' }), {
        status: 400,
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      });
    }

    const admin = createClient(supabaseUrl, serviceRoleKey);
    const { data: match, error: matchErr } = await admin
      .from('matches')
      .select('*')
      .eq('id', matchId)
      .single();

    if (matchErr || !match || (match.user1_id !== user.id && match.user2_id !== user.id)) {
      return new Response(JSON.stringify({ error: 'Match not found' }), {
        status: 404,
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      });
    }

    if (!forceRegenerate && Array.isArray(match.ai_questions) && match.ai_questions.length === 3) {
      return new Response(JSON.stringify({ questions: match.ai_questions, source: 'cached' }), {
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      });
    }

    const { data: profiles } = await admin
      .from('profiles')
      .select('id, display_name, age, city, icebreaker_1, icebreaker_2, icebreaker_3')
      .in('id', [match.user1_id, match.user2_id]);

    const userA = profiles?.[0];
    const userB = profiles?.[1];

    let questions = selectVariedCuratedScenarios(
      matchId,
      forceRegenerate ? Math.floor(Date.now() / 1000) : 0
    );
    let source: 'gemini' | 'curated_fallback' = 'curated_fallback';

    if (geminiApiKey) {
      const prompt = `Generate exactly 3 realistic, engaging dating and relationship scenario questions tailored to two people who just matched on FLOAT.
Person A: ${userA?.display_name || 'User A'} (${userA?.age || 28}, ${userA?.city || 'City'}, tags: ${[userA?.icebreaker_1, userA?.icebreaker_2, userA?.icebreaker_3].filter(Boolean).join(', ')}).
Person B: ${userB?.display_name || 'User B'} (${userB?.age || 28}, ${userB?.city || 'City'}, tags: ${[userB?.icebreaker_1, userB?.icebreaker_2, userB?.icebreaker_3].filter(Boolean).join(', ')}).
Return a JSON array of 3 objects, each with "scenario" (string, 1-2 sentences) and "options" (array of exactly 3 distinct, natural multiple-choice strings).`;

      for (const model of ['gemini-2.5-flash', 'gemini-2.0-flash']) {
        try {
          const generated = await callGeminiModel(model, geminiApiKey, prompt);
          if (generated) {
            questions = generated;
            source = 'gemini';
            break;
          }
        } catch (err) {
          console.warn(`Gemini ${model} error:`, (err as Error).message);
        }
      }
    }

    await admin
      .from('matches')
      .update({
        ai_questions: questions,
        ...(forceRegenerate
          ? { compatibility_status: 'pending_ai_test', answers_by_user: {}, compatibility_score: null }
          : {}),
      })
      .eq('id', matchId);

    return new Response(JSON.stringify({ questions, source }), {
      headers: { ...corsHeaders, 'Content-Type': 'application/json' },
    });
  } catch (err) {
    return new Response(JSON.stringify({ error: (err as Error).message }), {
      status: 500,
      headers: { ...corsHeaders, 'Content-Type': 'application/json' },
    });
  }
});

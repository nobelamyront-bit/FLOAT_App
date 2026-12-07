import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';
import { corsHeaders } from '../_shared/cors.ts';

const FALLBACK_SCENARIOS = [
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
];

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }

  try {
    const supabaseUrl = Deno.env.get('SUPABASE_URL')!;
    const supabaseAnonKey = Deno.env.get('SUPABASE_ANON_KEY')!;
    const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
    const geminiApiKey = Deno.env.get('GEMINI_API_KEY') || '';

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
      return new Response(JSON.stringify({ questions: match.ai_questions }), {
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      });
    }

    const { data: profiles } = await admin
      .from('profiles')
      .select('id, display_name, age, icebreaker_1, icebreaker_2, icebreaker_3')
      .in('id', [match.user1_id, match.user2_id]);

    const userA = profiles?.[0];
    const userB = profiles?.[1];

    let questions = FALLBACK_SCENARIOS.map((item, idx) => ({
      id: `ai_fallback_${Date.now()}_${idx}`,
      scenario: item.scenario,
      options: item.options,
    }));

    if (geminiApiKey) {
      const prompt = `Generate 3 realistic, engaging dating and relationship scenario questions for two people who just matched on a dating app.
Person A: ${userA?.display_name || 'User A'} (${userA?.age || 28}, tags: ${[userA?.icebreaker_1, userA?.icebreaker_2, userA?.icebreaker_3].filter(Boolean).join(', ')}).
Person B: ${userB?.display_name || 'User B'} (${userB?.age || 28}, tags: ${[userB?.icebreaker_1, userB?.icebreaker_2, userB?.icebreaker_3].filter(Boolean).join(', ')}).
Each question should present a relatable dating/couple scenario with 3 distinct multiple-choice answers.`;

      const geminiRes = await fetch(
        `https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=${geminiApiKey}`,
        {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({
            contents: [{ parts: [{ text: prompt }] }],
            generationConfig: {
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

      if (geminiRes.ok) {
        const result = await geminiRes.json();
        const rawText = result?.candidates?.[0]?.content?.parts?.[0]?.text;
        if (rawText) {
          const parsed = JSON.parse(rawText);
          if (Array.isArray(parsed) && parsed.length >= 3) {
            questions = parsed.slice(0, 3).map((q: { scenario: string; options?: string[] }, idx: number) => ({
              id: `ai_q_${Date.now()}_${idx}`,
              scenario: q.scenario,
              options:
                Array.isArray(q.options) && q.options.length >= 3
                  ? q.options.slice(0, 3)
                  : FALLBACK_SCENARIOS[idx].options,
            }));
          }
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

    return new Response(JSON.stringify({ questions }), {
      headers: { ...corsHeaders, 'Content-Type': 'application/json' },
    });
  } catch (err) {
    return new Response(JSON.stringify({ error: (err as Error).message }), {
      status: 500,
      headers: { ...corsHeaders, 'Content-Type': 'application/json' },
    });
  }
});

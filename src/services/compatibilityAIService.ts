import { FALLBACK_COMPATIBILITY_SCENARIOS } from '../constants/options';
import type { AIScenarioQuestion, Profile } from '../types';

function getDeterministicFallback(userA?: Profile | null, userB?: Profile | null): AIScenarioQuestion[] {
  const seedOffset =
    ((userA?.id?.charCodeAt(userA.id.length - 1) || 1) +
      (userB?.id?.charCodeAt(userB.id.length - 1) || 2)) %
    FALLBACK_COMPATIBILITY_SCENARIOS.length;

  return [0, 1, 2].map((i) => {
    const item =
      FALLBACK_COMPATIBILITY_SCENARIOS[(i + seedOffset) % FALLBACK_COMPATIBILITY_SCENARIOS.length];
    return {
      id: `ai_fallback_${Date.now()}_${i}`,
      scenario: item.scenario,
      options: item.options,
    };
  });
}

export const CompatibilityAIService = {
  async generateThreeScenarioQuestions(
    userA?: Profile | null,
    userB?: Profile | null
  ): Promise<AIScenarioQuestion[]> {
    const apiKey = import.meta.env?.VITE_GEMINI_API_KEY?.trim() || '';
    const proxyUrl = import.meta.env?.VITE_COMPATIBILITY_API_URL?.trim() || '';

    // Avoid doomed network retries (~2.4s latency) when neither a proxy endpoint nor key is configured
    if (!apiKey && !proxyUrl) {
      return getDeterministicFallback(userA, userB);
    }

    const prompt = `Generate 3 realistic, engaging dating and relationship scenario questions for two people who just matched on a dating app.
Person A: ${userA?.display_name || 'User A'} (${userA?.age || 28}, tags: ${[userA?.icebreaker_1, userA?.icebreaker_2, userA?.icebreaker_3].filter(Boolean).join(', ')}).
Person B: ${userB?.display_name || 'User B'} (${userB?.age || 28}, tags: ${[userB?.icebreaker_1, userB?.icebreaker_2, userB?.icebreaker_3].filter(Boolean).join(', ')}).
Each question should present a relatable dating/couple scenario (weekend plans, communication, conflict style, romance, or shared values) with 3 distinct, natural multiple-choice answers so both partners can be graded on how well their choices align.`;

    const payload = {
      contents: [{ parts: [{ text: prompt }] }],
      generationConfig: {
        responseMimeType: 'application/json',
        responseSchema: {
          type: 'ARRAY',
          items: {
            type: 'OBJECT',
            properties: {
              scenario: { type: 'STRING' },
              options: {
                type: 'ARRAY',
                items: { type: 'STRING' },
              },
            },
            required: ['scenario', 'options'],
          },
        },
      },
    };

    const apiUrl =
      proxyUrl ||
      `https://generativelanguage.googleapis.com/v1beta/models/gemini-3-flash-preview:generateContent?key=${apiKey}`;

    for (let attempt = 0; attempt < 2; attempt++) {
      try {
        const res = await fetch(apiUrl, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify(payload),
        });
        if (!res.ok) throw new Error('Gemini API unavailable');
        const result = await res.json();
        const rawText = result?.candidates?.[0]?.content?.parts?.[0]?.text;
        if (rawText) {
          const parsed = JSON.parse(rawText);
          if (Array.isArray(parsed) && parsed.length >= 3) {
            return parsed.slice(0, 3).map((q: { scenario: string; options?: string[] }, idx: number) => ({
              id: `ai_q_${Date.now()}_${idx}`,
              scenario: q.scenario,
              options:
                Array.isArray(q.options) && q.options.length >= 3
                  ? q.options.slice(0, 3)
                  : FALLBACK_COMPATIBILITY_SCENARIOS[idx].options,
            }));
          }
        }
      } catch {
        await new Promise((r) => setTimeout(r, 800 * (attempt + 1)));
      }
    }

    return getDeterministicFallback(userA, userB);
  },
};

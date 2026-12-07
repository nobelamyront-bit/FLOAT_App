import { beforeEach, describe, expect, it } from 'vitest';
import { CompatibilityAIService } from '../services/compatibilityAIService';
import { DataService } from '../services/dataService';
import { MatchingService } from '../services/matchingService';
import { SchedulerService } from '../services/schedulerService';
import { isMutuallyCompatibleOrientation } from '../utils/compatibility';

function installMemoryLocalStorage() {
  const store = new Map<string, string>();
  Object.defineProperty(globalThis, 'localStorage', {
    configurable: true,
    value: {
      getItem: (key: string) => (store.has(key) ? store.get(key)! : null),
      setItem: (key: string, value: string) => {
        store.set(key, String(value));
      },
      removeItem: (key: string) => {
        store.delete(key);
      },
      clear: () => {
        store.clear();
      },
    },
  });
}

describe('FLOAT Modular Services & Bug Fixes', () => {
  beforeEach(() => {
    installMemoryLocalStorage();
    DataService.resetToSeed();
  });

  it('generates 10 daily picks prioritizing mutually compatible orientations', () => {
    const maya = DataService.getProfileById('usr_01')!; // Woman, Straight
    const picks = DataService.getDailyPicks(maya.id, 1);

    expect(picks).toHaveLength(10);
    // Day 1 should include a weekly wildcard
    expect(picks.some((p) => p.is_wildcard)).toBe(true);

    // Top picks should prioritize mutually compatible orientation candidates first
    const firstProfile = DataService.getProfileById(picks[0].suggested_user_id)!;
    expect(isMutuallyCompatibleOrientation(maya, firstProfile)).toBe(true);
  });

  it('enforces 24h Pop Shield so popped_count does not increment while shielded', () => {
    const julian = DataService.getProfileById('usr_02')!;
    const initialPopCount = julian.popped_count;

    // Julian activates 24h Pop Shield (costs 2 of 3 starting bubbles)
    const shieldRes = DataService.spendBubblesForPerk(julian.id, 'pop_shield', 1);
    expect(shieldRes.ok).toBe(true);
    if (shieldRes.ok) {
      expect(shieldRes.monetization.isPopShieldActive).toBe(true);
      expect(shieldRes.monetization.bubbles).toBe(1);
    }

    // Maya gets her daily picks and pops Julian if present (or via direct pick)
    const mayaPicks = DataService.getDailyPicks('usr_01', 1);
    const julianPick = mayaPicks.find((p) => p.suggested_user_id === julian.id);
    expect(julianPick).toBeDefined();

    DataService.saveDecision(julianPick!.id, 'pop');
    const julianAfterPop = DataService.getProfileById('usr_02')!;
    expect(julianAfterPop.popped_count).toBe(initialPopCount);

    // Rewinding a shielded pop must not decrement below initialPopCount
    const rewindRes = DataService.rewindLastPop('usr_01', 1);
    expect(rewindRes.ok).toBe(true);
    expect(DataService.getProfileById('usr_02')!.popped_count).toBe(initialPopCount);
  });

  it('pins Super Float user to #1 spot for targeted users daily picks', () => {
    const maya = DataService.getProfileById('usr_01')!;
    const res = DataService.spendBubblesForPerk(maya.id, 'super_float', 1);
    expect(res.ok).toBe(true);

    const db = DataService._loadDB();
    const targets = db.wallets[maya.id].superFloatTargetsOnDay?.[1] || [];
    expect(targets.length).toBeGreaterThan(0);

    const targetPicks = DataService.getDailyPicks(targets[0], 1);
    expect(targetPicks[0].suggested_user_id).toBe(maya.id);
    expect(targetPicks[0].is_super_float).toBe(true);
  });

  it('runs 8PM reckoning, creates match, and gates chat on 2/3 AI compatibility', async () => {
    const picks = DataService.getDailyPicks('usr_01', 1);
    DataService.saveDecision(picks[0].id, 'float');

    SchedulerService.advanceTo8PM('usr_01');
    const queue = MatchingService.runReckoningForUser('usr_01', 1);
    expect(queue.length).toBeGreaterThan(0);

    const { match } = DataService.resolveReckoningItem(queue[0].id, 'accept');
    expect(match).not.toBeNull();
    expect(match!.compatibility_status).toBe('pending_ai_test');

    const questions = await CompatibilityAIService.generateThreeScenarioQuestions(
      DataService.getProfileById('usr_01'),
      DataService.getProfileById(match!.user2_id)
    );
    expect(questions).toHaveLength(3);

    DataService.setMatchAIQuestions(match!.id, questions);
    const passed = DataService.submitCompatibilityAnswers(match!.id, 'usr_01', [0, 1, 2], 'pass');
    expect(passed?.compatibility_status).toBe('passed');
    expect(passed?.compatibility_score).toBe(3);
  });
});

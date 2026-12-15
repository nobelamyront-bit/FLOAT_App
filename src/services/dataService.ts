import { SEED_PROFILES } from '../constants/seedProfiles';
import { STORAGE_KEY } from '../constants/options';
import type {
  AIScenarioQuestion,
  BubblePerkType,
  ChatMessage,
  DailyPick,
  FloatDatabase,
  MatchRecord,
  MonetizationSummary,
  PartnerSimulationMode,
  PopLogEntry,
  Profile,
  ReckoningItem,
  SimState,
  WalletState,
} from '../types';
import {
  calculateProximityScore,
  isMutuallyCompatibleOrientation,
  isPopShieldActiveForWallet,
} from '../utils/compatibility';

function createDefaultWallet(): WalletState {
  return {
    bubbles: 3,
    rewindsUsedOnDay: {},
    superFloatedOnDay: {},
    superFloatTargetsOnDay: {},
    wildcardPassOnDay: {},
    popShieldExpiresAt: null,
    ghostExpiresAt: null,
    lastLookMatchIds: [],
  };
}

function createInitialDB(): FloatDatabase {
  return {
    profiles: SEED_PROFILES.map((p) => ({ ...p })),
    dailyPicks: [],
    reckoningQueue: [],
    matches: [],
    messages: [],
    subscriptions: [],
    popLog: [],
    wallets: {},
    simState: {
      dayNumber: 1,
      isReckoningTime: false,
      isEarlyBirdHour: false,
    },
  };
}

function incrementPoppedCountIfUnshielded(
  db: FloatDatabase,
  targetUserId: string,
  nowMs = Date.now()
): boolean {
  const shielded = isPopShieldActiveForWallet(db.wallets[targetUserId], nowMs);
  if (shielded) return false;

  const idx = db.profiles.findIndex((p) => p.id === targetUserId);
  if (idx !== -1) {
    db.profiles[idx] = {
      ...db.profiles[idx],
      popped_count: (db.profiles[idx].popped_count || 0) + 1,
    };
  }
  return true;
}

export const DataService = {
  _loadDB(): FloatDatabase {
    try {
      const raw = typeof localStorage !== 'undefined' ? localStorage.getItem(STORAGE_KEY) : null;
      if (raw) {
        const parsed = JSON.parse(raw) as Partial<FloatDatabase>;
        return {
          profiles:
            Array.isArray(parsed.profiles) && parsed.profiles.length > 0
              ? parsed.profiles
              : SEED_PROFILES.map((p) => ({ ...p })),
          dailyPicks: Array.isArray(parsed.dailyPicks) ? parsed.dailyPicks : [],
          reckoningQueue: Array.isArray(parsed.reckoningQueue) ? parsed.reckoningQueue : [],
          matches: Array.isArray(parsed.matches) ? parsed.matches : [],
          messages: Array.isArray(parsed.messages) ? parsed.messages : [],
          subscriptions: Array.isArray(parsed.subscriptions) ? parsed.subscriptions : [],
          popLog: Array.isArray(parsed.popLog) ? parsed.popLog : [],
          wallets: parsed.wallets && typeof parsed.wallets === 'object' ? parsed.wallets : {},
          simState: {
            dayNumber: parsed.simState?.dayNumber ?? 1,
            isReckoningTime: Boolean(parsed.simState?.isReckoningTime),
            isEarlyBirdHour: Boolean(parsed.simState?.isEarlyBirdHour),
          },
        };
      }
    } catch (e) {
      console.error('Failed to read local DB:', e);
    }

    const initialDB = createInitialDB();
    this._saveDB(initialDB);
    return initialDB;
  },

  _saveDB(db: FloatDatabase): void {
    try {
      if (typeof localStorage !== 'undefined') {
        localStorage.setItem(STORAGE_KEY, JSON.stringify(db));
      }
    } catch (e) {
      console.error('Failed to persist local DB:', e);
    }
  },

  getProfiles(): Profile[] {
    return this._loadDB().profiles;
  },

  getProfileById(id: string): Profile | null {
    return this._loadDB().profiles.find((p) => p.id === id) || null;
  },

  getProfilesMap(): Record<string, Profile> {
    const profiles = this._loadDB().profiles;
    return profiles.reduce<Record<string, Profile>>((acc, p) => {
      acc[p.id] = p;
      return acc;
    }, {});
  },

  upsertProfile(profileData: Profile): Profile {
    const db = this._loadDB();
    const existingIndex = db.profiles.findIndex((p) => p.id === profileData.id);
    const record: Profile = {
      ...profileData,
      popped_count: typeof profileData.popped_count === 'number' ? profileData.popped_count : 0,
      is_ghost: Boolean(profileData.is_ghost),
      created_at: profileData.created_at || new Date().toISOString(),
    };

    if (existingIndex >= 0) {
      db.profiles[existingIndex] = { ...db.profiles[existingIndex], ...record };
    } else {
      db.profiles.unshift(record);
    }
    this._saveDB(db);
    return record;
  },

  resetToSeed(): FloatDatabase {
    const freshDB = createInitialDB();
    this._saveDB(freshDB);
    return freshDB;
  },

  getSimState(): SimState {
    return this._loadDB().simState;
  },

  updateSimState(patch: Partial<SimState>): SimState {
    const db = this._loadDB();
    db.simState = { ...db.simState, ...patch };
    this._saveDB(db);
    return db.simState;
  },

  // --- MONETIZATION & PERKS (FLOAT+, BUBBLES, LAST LOOK) ---
  getUserMonetization(userId: string): MonetizationSummary {
    const db = this._loadDB();
    const now = Date.now();
    const sub = db.subscriptions.find(
      (s) => s.user_id === userId && new Date(s.expires_at).getTime() > now
    );
    const wallet = db.wallets[userId] || createDefaultWallet();
    const isGhostActive =
      Boolean(wallet.ghostExpiresAt) && new Date(wallet.ghostExpiresAt as string).getTime() > now;
    const isPopShieldActive = isPopShieldActiveForWallet(wallet, now);

    return {
      isFloatPlus: Boolean(sub),
      subscription: sub || null,
      bubbles: wallet.bubbles ?? 0,
      rewindsUsedOnDay: wallet.rewindsUsedOnDay || {},
      superFloatedOnDay: wallet.superFloatedOnDay || {},
      wildcardPassOnDay: wallet.wildcardPassOnDay || {},
      isGhostActive,
      ghostExpiresAt: wallet.ghostExpiresAt,
      isPopShieldActive,
      popShieldExpiresAt: wallet.popShieldExpiresAt,
      lastLookMatchIds: wallet.lastLookMatchIds || [],
    };
  },

  simulatePurchaseFloatPlus(
    userId: string,
    plan: 'monthly' | 'quarterly' = 'monthly'
  ): MonetizationSummary {
    const db = this._loadDB();
    const days = plan === 'quarterly' ? 90 : 30;
    const expiresAt = new Date(Date.now() + days * 24 * 3600 * 1000).toISOString();
    db.subscriptions = db.subscriptions.filter((s) => s.user_id !== userId);
    db.subscriptions.push({
      id: `sub_${Date.now()}`,
      user_id: userId,
      tier: `float_plus_${plan}`,
      expires_at: expiresAt,
    });
    this._saveDB(db);
    return this.getUserMonetization(userId);
  },

  simulatePurchaseBubbles(userId: string, packSize: number): MonetizationSummary {
    const db = this._loadDB();
    const current = db.wallets[userId] || createDefaultWallet();
    current.bubbles = (current.bubbles || 0) + packSize;
    db.wallets[userId] = current;
    this._saveDB(db);
    return this.getUserMonetization(userId);
  },

  toggleGhostFloat(userId: string): MonetizationSummary {
    const db = this._loadDB();
    const current = db.wallets[userId] || createDefaultWallet();
    const isCurrentlyActive =
      Boolean(current.ghostExpiresAt) &&
      new Date(current.ghostExpiresAt as string).getTime() > Date.now();
    current.ghostExpiresAt = isCurrentlyActive
      ? null
      : new Date(Date.now() + 7 * 24 * 3600 * 1000).toISOString();
    db.wallets[userId] = current;

    const pIdx = db.profiles.findIndex((p) => p.id === userId);
    if (pIdx !== -1) {
      db.profiles[pIdx] = { ...db.profiles[pIdx], is_ghost: !isCurrentlyActive };
    }
    this._saveDB(db);
    return this.getUserMonetization(userId);
  },

  spendBubblesForPerk(
    userId: string,
    perkType: BubblePerkType,
    dayNumber: number
  ): { ok: true; monetization: MonetizationSummary } | { ok: false; error: string } {
    const db = this._loadDB();
    const wallet = db.wallets[userId] || createDefaultWallet();

    const costs: Record<BubblePerkType, number> = {
      super_float: 1,
      pop_shield: 2,
      wildcard_pass: 3,
    };
    const cost = costs[perkType] || 0;
    if ((wallet.bubbles || 0) < cost) {
      return { ok: false, error: 'Not enough Bubbles' };
    }

    wallet.bubbles -= cost;

    if (perkType === 'super_float') {
      wallet.superFloatedOnDay = { ...(wallet.superFloatedOnDay || {}), [dayNumber]: true };
      const me = db.profiles.find((p) => p.id === userId);
      const candidates = db.profiles
        .filter((p) => p.id !== userId)
        .sort((a, b) => {
          const compatA = me && isMutuallyCompatibleOrientation(me, a) ? 1 : 0;
          const compatB = me && isMutuallyCompatibleOrientation(me, b) ? 1 : 0;
          return compatB - compatA;
        })
        .slice(0, 5)
        .map((p) => p.id);

      wallet.superFloatTargetsOnDay = {
        ...(wallet.superFloatTargetsOnDay || {}),
        [dayNumber]: candidates,
      };

      // Also pin into any already-generated daily picks for those target users
      for (const targetId of candidates) {
        const targetPicks = db.dailyPicks.filter(
          (p) => p.user_id === targetId && p.pick_date === dayNumber
        );
        if (targetPicks.length === 0) continue;

        const existingPin = targetPicks.find((p) => p.suggested_user_id === userId);
        if (existingPin) {
          existingPin.is_super_float = true;
          existingPin.order_index = -1;
        } else {
          const replaceCandidate = [...targetPicks]
            .reverse()
            .find((p) => !p.is_popped && !p.is_saved);
          if (replaceCandidate) {
            const rIdx = db.dailyPicks.findIndex((p) => p.id === replaceCandidate.id);
            if (rIdx !== -1) {
              db.dailyPicks[rIdx] = {
                ...db.dailyPicks[rIdx],
                id: `pick_sf_${targetId}_d${dayNumber}_${userId}`,
                suggested_user_id: userId,
                order_index: -1,
                is_wildcard: false,
                is_super_float: true,
              };
            }
          }
        }
      }
    } else if (perkType === 'pop_shield') {
      wallet.popShieldExpiresAt = new Date(Date.now() + 24 * 3600 * 1000).toISOString();
    } else if (perkType === 'wildcard_pass') {
      wallet.wildcardPassOnDay = { ...(wallet.wildcardPassOnDay || {}), [dayNumber]: true };
      const existingPicks = db.dailyPicks.filter(
        (p) => p.user_id === userId && p.pick_date === dayNumber
      );
      const alreadyIds = new Set(existingPicks.map((p) => p.suggested_user_id));
      alreadyIds.add(userId);
      const extras: DailyPick[] = db.profiles
        .filter((p) => !alreadyIds.has(p.id))
        .slice(0, 5)
        .map((cand, idx) => ({
          id: `pick_wcpass_${userId}_d${dayNumber}_${cand.id}`,
          user_id: userId,
          suggested_user_id: cand.id,
          pick_date: dayNumber,
          order_index: existingPicks.length + idx,
          is_popped: false,
          is_saved: false,
          is_wildcard: true,
        }));
      db.dailyPicks.push(...extras);
    }

    db.wallets[userId] = wallet;
    this._saveDB(db);
    return { ok: true, monetization: this.getUserMonetization(userId) };
  },

  rewindLastPop(
    userId: string,
    dayNumber: number
  ): { ok: true; pickId: string } | { ok: false; error: string } {
    const db = this._loadDB();
    const wallet = db.wallets[userId] || createDefaultWallet();
    if (wallet.rewindsUsedOnDay?.[dayNumber]) {
      return { ok: false, error: 'Daily Rewind already used today' };
    }

    const poppedToday = db.dailyPicks
      .filter((p) => p.user_id === userId && p.pick_date === dayNumber && p.is_popped)
      .reverse();

    if (poppedToday.length === 0) {
      return { ok: false, error: 'No popped balloons to rewind today' };
    }

    const targetPick = poppedToday[0];
    const pIdx = db.dailyPicks.findIndex((p) => p.id === targetPick.id);
    db.dailyPicks[pIdx] = {
      ...db.dailyPicks[pIdx],
      is_popped: false,
      is_saved: false,
      decided_at: null,
    };

    const wasShielded = isPopShieldActiveForWallet(db.wallets[targetPick.suggested_user_id]);
    const candIdx = db.profiles.findIndex((p) => p.id === targetPick.suggested_user_id);
    if (!wasShielded && candIdx !== -1 && db.profiles[candIdx].popped_count > 0) {
      db.profiles[candIdx] = {
        ...db.profiles[candIdx],
        popped_count: db.profiles[candIdx].popped_count - 1,
      };
    }

    wallet.rewindsUsedOnDay = { ...(wallet.rewindsUsedOnDay || {}), [dayNumber]: true };
    db.wallets[userId] = wallet;
    this._saveDB(db);
    return { ok: true, pickId: targetPick.id };
  },

  getWhoPoppedMe(userId: string): Array<{ id: string; popper: Profile; popped_at: string }> {
    const db = this._loadDB();
    const realPoppers = db.popLog
      .filter((entry) => entry.popped_id === userId)
      .map((entry) => ({
        id: entry.id,
        popper: db.profiles.find((p) => p.id === entry.popper_id),
        popped_at: entry.popped_at,
      }))
      .filter((item): item is { id: string; popper: Profile; popped_at: string } =>
        Boolean(item.popper)
      );

    if (realPoppers.length > 0) return realPoppers;

    return db.profiles
      .filter((p) => p.id !== userId)
      .slice(12, 15)
      .map((popper, i) => ({
        id: `seed_poplog_${userId}_${popper.id}`,
        popper,
        popped_at: new Date(Date.now() - (i + 1) * 3600 * 1000).toISOString(),
      }));
  },

  simulatePurchaseLastLook(userId: string, matchId: string, icebreakerText: string): boolean {
    const db = this._loadDB();
    const wallet = db.wallets[userId] || createDefaultWallet();
    if (!wallet.lastLookMatchIds.includes(matchId)) {
      wallet.lastLookMatchIds.push(matchId);
    }
    db.wallets[userId] = wallet;

    db.messages.push({
      id: `msg_lastlook_${Date.now()}`,
      match_id: matchId,
      sender_id: userId,
      content: `✨ [LAST LOOK ICEBREAKER]: ${icebreakerText}`,
      created_at: new Date().toISOString(),
    });
    this._saveDB(db);
    return true;
  },

  getDailyPicks(userId: string, dayNumber: number): DailyPick[] {
    const db = this._loadDB();
    const existing = db.dailyPicks
      .filter((p) => p.user_id === userId && p.pick_date === dayNumber)
      .sort((a, b) => a.order_index - b.order_index);
    if (existing.length > 0) {
      return existing;
    }

    const me = db.profiles.find((p) => p.id === userId);
    const myTags = new Set([me?.icebreaker_1, me?.icebreaker_2, me?.icebreaker_3].filter(Boolean));
    const isWeeklyWildcardDay = dayNumber % 7 === 1;
    const seenIds = new Set(
      db.dailyPicks
        .filter((pick) => pick.user_id === userId && pick.pick_date < dayNumber)
        .map((pick) => pick.suggested_user_id)
    );

    // Collect any active Super Floats targeting this user today
    const superFloatSenders = new Set<string>();
    for (const [senderId, wallet] of Object.entries(db.wallets)) {
      if (
        senderId !== userId &&
        wallet?.superFloatedOnDay?.[dayNumber] &&
        wallet?.superFloatTargetsOnDay?.[dayNumber]?.includes(userId)
      ) {
        superFloatSenders.add(senderId);
      }
    }

    const scoredCandidates = db.profiles
      .filter((p) => p.id !== userId)
      .map((cand) => {
        const candTags = [cand.icebreaker_1, cand.icebreaker_2, cand.icebreaker_3];
        const sharedCount = candTags.filter((t) => myTags.has(t)).length;
        const orientationBonus = me && isMutuallyCompatibleOrientation(me, cand) ? 1000 : 0;
        const proximityBonus = calculateProximityScore(me, cand);
        const superFloatBonus = superFloatSenders.has(cand.id) ? 5000 : 0;
        const hash = (cand.id.charCodeAt(cand.id.length - 1) + dayNumber * 7) % 10;
        return {
          cand,
          sharedCount,
          isSuperFloat: superFloatSenders.has(cand.id),
          score: superFloatBonus + orientationBonus + sharedCount * 10 + proximityBonus + hash +
            (seenIds.has(cand.id) ? 0 : 400),
        };
      })
      .sort((a, b) => b.score - a.score);

    const top9 = scoredCandidates.slice(0, 9).map((item) => ({
      cand: item.cand,
      is_wildcard: false,
      is_super_float: item.isSuperFloat,
    }));

    const remainingPool = scoredCandidates.slice(9);
    const wildcardEntry =
      remainingPool.sort((a, b) => a.sharedCount - b.sharedCount)[0] || scoredCandidates[9];

    const final10 = [
      ...top9,
      ...(wildcardEntry
        ? [
            {
              cand: wildcardEntry.cand,
              is_wildcard: isWeeklyWildcardDay,
              is_super_float: wildcardEntry.isSuperFloat,
            },
          ]
        : []),
    ].slice(0, 10);

    const newPicks: DailyPick[] = final10.map(
      ({ cand, is_wildcard, is_super_float }, index) => ({
        id: `pick_${userId}_d${dayNumber}_${cand.id}`,
        user_id: userId,
        suggested_user_id: cand.id,
        pick_date: dayNumber,
        order_index: index,
        is_popped: false,
        is_saved: false,
        is_wildcard: Boolean(is_wildcard),
        is_super_float: Boolean(is_super_float),
      })
    );

    db.dailyPicks.push(...newPicks);
    this._saveDB(db);
    return newPicks;
  },

  saveDecision(pickId: string, decision: 'pop' | 'float'): DailyPick | null {
    const db = this._loadDB();
    const idx = db.dailyPicks.findIndex((p) => p.id === pickId);
    if (idx === -1) return null;

    const pick = db.dailyPicks[idx];
    const wasPopped = pick.is_popped;

    const updatedPick: DailyPick = {
      ...pick,
      is_popped: decision === 'pop',
      is_saved: decision === 'float',
      decided_at: new Date().toISOString(),
    };
    db.dailyPicks[idx] = updatedPick;

    if (decision === 'pop' && !wasPopped) {
      const incremented = incrementPoppedCountIfUnshielded(db, pick.suggested_user_id);
      const entry: PopLogEntry = {
        id: `pop_${Date.now()}_${Math.random().toString(36).slice(2, 7)}`,
        popper_id: pick.user_id,
        popped_id: pick.suggested_user_id,
        popped_at: new Date().toISOString(),
        shielded: !incremented,
      };
      db.popLog.push(entry);
    }

    this._saveDB(db);
    return updatedPick;
  },

  getReckoningQueue(userId: string): ReckoningItem[] {
    const db = this._loadDB();
    return db.reckoningQueue.filter((item) => item.user_id === userId);
  },

  saveReckoningItems(items: ReckoningItem[]): void {
    if (!items || items.length === 0) return;
    const db = this._loadDB();
    const existingKeys = new Set(
      db.reckoningQueue.map((r) => `${r.user_id}_${r.suitor_id}_${r.day_number}`)
    );
    for (const item of items) {
      const key = `${item.user_id}_${item.suitor_id}_${item.day_number}`;
      if (!existingKeys.has(key)) {
        db.reckoningQueue.push(item);
        existingKeys.add(key);
      }
    }
    this._saveDB(db);
  },

  resolveReckoningItem(
    itemId: string,
    decision: 'accept' | 'pop'
  ): { item: ReckoningItem | null; match: MatchRecord | null } {
    const db = this._loadDB();
    const idx = db.reckoningQueue.findIndex((r) => r.id === itemId);
    if (idx === -1) return { item: null, match: null };

    const item = db.reckoningQueue[idx];
    const updatedItem: ReckoningItem = {
      ...item,
      status: decision === 'accept' ? 'accepted' : 'popped',
      resolved_at: new Date().toISOString(),
    };
    db.reckoningQueue[idx] = updatedItem;

    let createdMatch: MatchRecord | null = null;
    if (decision === 'pop' && item.status !== 'popped') {
      const incremented = incrementPoppedCountIfUnshielded(db, item.suitor_id);
      db.popLog.push({
        id: `pop_reck_${Date.now()}_${Math.random().toString(36).slice(2, 7)}`,
        popper_id: item.user_id,
        popped_id: item.suitor_id,
        popped_at: new Date().toISOString(),
        shielded: !incremented,
      });
    } else if (decision === 'accept') {
      const existingMatch = db.matches.find(
        (m) =>
          (m.user1_id === item.user_id && m.user2_id === item.suitor_id) ||
          (m.user1_id === item.suitor_id && m.user2_id === item.user_id)
      );
      if (existingMatch) {
        createdMatch = existingMatch;
      } else {
        const now = Date.now();
        createdMatch = {
          id: `match_${now}_${Math.random().toString(36).slice(2, 7)}`,
          user1_id: item.user_id,
          user2_id: item.suitor_id,
          created_at: new Date(now).toISOString(),
          chat_expires_at: new Date(now + 72 * 3600 * 1000).toISOString(),
          is_fate_match: Boolean(item.is_fate_match),
          is_locked: false,
          compatibility_status: 'pending_ai_test',
          ai_questions: [],
          answers_by_user: {},
          compatibility_score: null,
        };
        db.matches.unshift(createdMatch);
      }
    }

    this._saveDB(db);
    return { item: updatedItem, match: createdMatch };
  },

  setMatchAIQuestions(matchId: string, questions: AIScenarioQuestion[]): MatchRecord | null {
    const db = this._loadDB();
    const idx = db.matches.findIndex((m) => m.id === matchId);
    if (idx === -1) return null;
    db.matches[idx] = {
      ...db.matches[idx],
      ai_questions: questions,
    };
    this._saveDB(db);
    return db.matches[idx];
  },

  submitCompatibilityAnswers(
    matchId: string,
    userId: string,
    userAnswersArray: number[],
    partnerSimulationMode: PartnerSimulationMode = 'auto'
  ): MatchRecord | null {
    const db = this._loadDB();
    const idx = db.matches.findIndex((m) => m.id === matchId);
    if (idx === -1) return null;

    const match = db.matches[idx];
    const partnerId = match.user1_id === userId ? match.user2_id : match.user1_id;
    const questions = match.ai_questions || [];
    const updatedAnswers: Record<string, number[]> = {
      ...(match.answers_by_user || {}),
      [userId]: userAnswersArray,
    };

    if (!updatedAnswers[partnerId] && questions.length === 3) {
      const userA = db.profiles.find((p) => p.id === userId);
      const userB = db.profiles.find((p) => p.id === partnerId);
      const tagsA = new Set(
        [userA?.icebreaker_1, userA?.icebreaker_2, userA?.icebreaker_3].filter(Boolean)
      );
      const sharedTags = [userB?.icebreaker_1, userB?.icebreaker_2, userB?.icebreaker_3].filter(
        (t) => Boolean(t) && tagsA.has(t)
      ).length;

      updatedAnswers[partnerId] = questions.map((q, qIdx) => {
        const myChoiceIdx = userAnswersArray[qIdx] ?? 0;
        if (partnerSimulationMode === 'pass') return myChoiceIdx;
        if (partnerSimulationMode === 'fail') return (myChoiceIdx + 1) % q.options.length;
        const shouldAlign = match.is_fate_match || sharedTags >= 1 ? qIdx < 2 : qIdx === 0;
        return shouldAlign ? myChoiceIdx : (myChoiceIdx + 1) % q.options.length;
      });
    }

    const ans1 = updatedAnswers[match.user1_id];
    const ans2 = updatedAnswers[match.user2_id];

    let status: MatchRecord['compatibility_status'] = 'pending_ai_test';
    let score: number | null = null;
    let updatedExpiresAt = match.chat_expires_at;

    if (Array.isArray(ans1) && Array.isArray(ans2) && questions.length === 3) {
      let matchedCount = 0;
      for (let i = 0; i < 3; i++) {
        if (ans1[i] === ans2[i]) matchedCount++;
      }
      score = matchedCount;
      if (matchedCount >= 2) {
        status = 'passed';
        updatedExpiresAt = new Date(Date.now() + 72 * 3600 * 1000).toISOString();
        db.messages.push({
          id: `msg_ai_pass_${Date.now()}`,
          match_id: match.id,
          sender_id: partnerId,
          content: `🎉 We scored ${matchedCount}/3 on the AI Compatibility Check! Glad we're on the same wavelength—what's your week looking like?`,
          created_at: new Date().toISOString(),
        });
      } else {
        status = 'failed';
      }
    }

    db.matches[idx] = {
      ...match,
      answers_by_user: updatedAnswers,
      compatibility_status: status,
      compatibility_score: score,
      chat_expires_at: updatedExpiresAt,
    };

    this._saveDB(db);
    return db.matches[idx];
  },

  retryCompatibilityTest(matchId: string, newQuestions: AIScenarioQuestion[]): MatchRecord | null {
    const db = this._loadDB();
    const idx = db.matches.findIndex((m) => m.id === matchId);
    if (idx === -1) return null;
    db.matches[idx] = {
      ...db.matches[idx],
      compatibility_status: 'pending_ai_test',
      ai_questions: newQuestions,
      answers_by_user: {},
      compatibility_score: null,
    };
    this._saveDB(db);
    return db.matches[idx];
  },

  getMatchesForUser(userId: string): MatchRecord[] {
    const db = this._loadDB();
    return db.matches.filter((m) => m.user1_id === userId || m.user2_id === userId);
  },

  expireMatchChat(matchId: string): MatchRecord | null {
    const db = this._loadDB();
    const idx = db.matches.findIndex((m) => m.id === matchId);
    if (idx === -1) return null;
    db.matches[idx] = {
      ...db.matches[idx],
      chat_expires_at: new Date(Date.now() - 60000).toISOString(),
      is_locked: true,
    };
    this._saveDB(db);
    return db.matches[idx];
  },

  unlockMatchChat(matchId: string): MatchRecord | null {
    const db = this._loadDB();
    const idx = db.matches.findIndex((m) => m.id === matchId);
    if (idx === -1) return null;
    db.matches[idx] = {
      ...db.matches[idx],
      chat_expires_at: new Date(Date.now() + 72 * 3600 * 1000).toISOString(),
      is_locked: false,
    };
    this._saveDB(db);
    return db.matches[idx];
  },

  getMessages(matchId: string): ChatMessage[] {
    const db = this._loadDB();
    return db.messages.filter((msg) => msg.match_id === matchId);
  },

  sendMessage(matchId: string, senderId: string, content: string): ChatMessage | null {
    const trimmed = (content || '').trim();
    if (!trimmed) return null;
    const db = this._loadDB();
    const msg: ChatMessage = {
      id: `msg_${Date.now()}_${Math.random().toString(36).slice(2, 6)}`,
      match_id: matchId,
      sender_id: senderId,
      content: trimmed,
      created_at: new Date().toISOString(),
    };
    db.messages.push(msg);
    this._saveDB(db);
    return msg;
  },
};

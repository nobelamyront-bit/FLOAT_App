import type { ReckoningItem } from '../types';
import { isMutuallyCompatibleOrientation } from '../utils/compatibility';
import { DataService } from './dataService';

export const MatchingService = {
  runReckoningForUser(userId: string, dayNumber: number): ReckoningItem[] {
    const db = DataService._loadDB();
    const me = db.profiles.find((p) => p.id === userId);
    const myPicks = db.dailyPicks.filter(
      (p) => p.user_id === userId && p.pick_date === dayNumber
    );
    const mySavedPicks = myPicks.filter((p) => p.is_saved);
    const mySavedIds = new Set(mySavedPicks.map((p) => p.suggested_user_id));
    const myWildcardIds = new Set(
      mySavedPicks.filter((p) => p.is_wildcard).map((p) => p.suggested_user_id)
    );
    const myPoppedIds = new Set(myPicks.filter((p) => p.is_popped).map((p) => p.suggested_user_id));

    const realAdmirers = db.dailyPicks
      .filter(
        (p) =>
          p.suggested_user_id === userId &&
          p.pick_date === dayNumber &&
          p.is_saved
      )
      .map((p) => p.user_id);

    const suitorPool = new Set(realAdmirers);

    const savedArray = Array.from(mySavedIds);
    savedArray.forEach((candId, idx) => {
      if (idx % 3 !== 2 || myWildcardIds.has(candId)) {
        suitorPool.add(candId);
      }
    });

    const extraCandidates = db.profiles
      .filter((p) => p.id !== userId && !myPoppedIds.has(p.id) && !suitorPool.has(p.id))
      .sort((a, b) => {
        const compatA = me && isMutuallyCompatibleOrientation(me, a) ? 1 : 0;
        const compatB = me && isMutuallyCompatibleOrientation(me, b) ? 1 : 0;
        return compatB - compatA;
      })
      .slice(0, 2);
    extraCandidates.forEach((c) => suitorPool.add(c.id));

    const now = Date.now();
    const items: ReckoningItem[] = Array.from(suitorPool).map((suitorId, index) => {
      const suitor = db.profiles.find((p) => p.id === suitorId);
      const isMutualFloat = mySavedIds.has(suitorId);
      const isFateMatch = isMutualFloat && myWildcardIds.has(suitorId);
      return {
        id: `reck_${userId}_${suitorId}_d${dayNumber}`,
        user_id: userId,
        suitor_id: suitorId,
        day_number: dayNumber,
        is_mutual_float: isMutualFloat,
        is_fate_match: isFateMatch,
        notification_text: isFateMatch
          ? `✨ FATE MATCH! ${suitor?.display_name || 'Your Wildcard'} floated you back!`
          : `${suitor?.display_name || 'Someone'} didn't pop and wants to connect with you...`,
        expires_at: new Date(now + 24 * 3600 * 1000).toISOString(),
        status: 'pending',
        created_at: new Date(now + index * 100).toISOString(),
      };
    });

    DataService.saveReckoningItems(items);
    return DataService.getReckoningQueue(userId);
  },
};

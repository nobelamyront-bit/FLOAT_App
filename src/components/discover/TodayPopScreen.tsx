import { useEffect, useState } from 'react';
import { CheckCircle2, RotateCcw } from 'lucide-react';
import { DataService } from '../../services/dataService';
import { SoundService } from '../../services/soundService';
import { SupabaseService } from '../../services/supabaseService';
import type { BackendMode, DailyPick, MonetizationSummary, Profile, SimState } from '../../types';
import { CountdownClock } from '../common/CountdownClock';
import { BalloonCard } from './BalloonCard';

interface TodayPopScreenProps {
  currentUser: Profile;
  backendMode: BackendMode;
  simState: SimState;
  monetization: MonetizationSummary;
  onAdvanceTo8PM: () => void;
  onAdvanceTo6PM: () => void;
  onAdvanceNewDay: () => void;
  onOpenReckoning: () => void;
  onOpenStore: () => void;
  onProfileMutated: () => void;
  onToast: (msg: string) => void;
}

export function TodayPopScreen({
  currentUser,
  backendMode,
  simState,
  monetization,
  onAdvanceTo8PM,
  onAdvanceTo6PM,
  onAdvanceNewDay,
  onOpenReckoning,
  onOpenStore,
  onProfileMutated,
  onToast,
}: TodayPopScreenProps) {
  const [picks, setPicks] = useState<DailyPick[]>([]);
  const [profilesMap, setProfilesMap] = useState<Record<string, Profile>>({});
  const [loading, setLoading] = useState(false);
  const [activeIndex, setActiveIndex] = useState(0);
  const [refreshKey, setRefreshKey] = useState(0);

  useEffect(() => {
    let cancelled = false;
    async function load() {
      if (!currentUser?.id) return;
      if (backendMode === 'sandbox') {
        const daily = DataService.getDailyPicks(currentUser.id, simState.dayNumber);
        if (cancelled) return;
        setPicks(daily);
        setProfilesMap(DataService.getProfilesMap());
        const firstUndecided = daily.findIndex((p) => !p.is_popped && !p.is_saved);
        setActiveIndex(firstUndecided === -1 ? daily.length : firstUndecided);
        return;
      }

      setLoading(true);
      try {
        const daily = await SupabaseService.getDailyPicks(simState.dayNumber);
        const map = await SupabaseService.getProfilesMap(daily.map((d) => d.suggested_user_id));
        if (cancelled) return;
        setPicks(daily);
        setProfilesMap(map);
        const firstUndecided = daily.findIndex((p) => !p.is_popped && !p.is_saved);
        setActiveIndex(firstUndecided === -1 ? daily.length : firstUndecided);
      } catch (err) {
        if (!cancelled) onToast((err as Error).message || 'Failed to load daily picks');
      } finally {
        if (!cancelled) setLoading(false);
      }
    }
    load();
    return () => {
      cancelled = true;
    };
  }, [currentUser?.id, backendMode, simState.dayNumber, refreshKey, onToast]);

  const decidedCount = picks.filter((p) => p.is_popped || p.is_saved).length;
  const poppedCountToday = picks.filter((p) => p.is_popped).length;
  const floatedCountToday = picks.filter((p) => p.is_saved).length;
  const allDecided = picks.length > 0 && decidedCount === picks.length;

  const currentPick = !allDecided ? picks[activeIndex] || null : null;
  const candidateProfile = currentPick ? profilesMap[currentPick.suggested_user_id] || null : null;

  const handleDecision = async (decision: 'pop' | 'float') => {
    if (!currentPick) return;
    if (backendMode === 'sandbox') {
      DataService.saveDecision(currentPick.id, decision);
      const refreshed = DataService.getDailyPicks(currentUser.id, simState.dayNumber);
      setPicks(refreshed);
      onProfileMutated();
      setActiveIndex(activeIndex + 1 < refreshed.length ? activeIndex + 1 : refreshed.length);
      return;
    }

    try {
      const updated = await SupabaseService.saveDecision(currentPick.id, decision);
      const next = picks.map((p) => (p.id === updated.id ? updated : p));
      setPicks(next);
      onProfileMutated();
      setActiveIndex(activeIndex + 1 < next.length ? activeIndex + 1 : next.length);
    } catch (err) {
      onToast((err as Error).message || 'Failed to save decision');
    }
  };

  const canRewind =
    monetization.isFloatPlus &&
    poppedCountToday > 0 &&
    !monetization.rewindsUsedOnDay?.[simState.dayNumber];

  const handleRewind = async () => {
    if (backendMode === 'sandbox') {
      const res = DataService.rewindLastPop(currentUser.id, simState.dayNumber);
      if (res.ok) {
        SoundService.playFloat();
        setRefreshKey((k) => k + 1);
        onProfileMutated();
        onToast('🎈 Balloon re-inflated! Daily FLOAT+ Rewind used.');
      } else {
        onToast(res.error);
      }
      return;
    }

    try {
      await SupabaseService.rewindLastPop(simState.dayNumber);
      SoundService.playFloat();
      setRefreshKey((k) => k + 1);
      onProfileMutated();
      onToast('🎈 Balloon re-inflated! Daily FLOAT+ Rewind used.');
    } catch (err) {
      onToast((err as Error).message || 'Failed to rewind');
    }
  };

  const handleReportBlock = async (targetUserId: string) => {
    if (backendMode === 'cloud') {
      try {
        await SupabaseService.reportAndBlockUser(targetUserId, 'Reported from Discover card', true);
        onToast('User reported and blocked.');
        setRefreshKey((k) => k + 1);
      } catch (err) {
        onToast((err as Error).message || 'Failed to report user');
      }
    } else if (currentPick) {
      DataService.saveDecision(currentPick.id, 'pop');
      onToast('User hidden & reported in sandbox.');
      setRefreshKey((k) => k + 1);
    }
  };

  return (
    <div className="max-w-xl mx-auto px-4 pt-3 space-y-4">
      <CountdownClock
        backendMode={backendMode}
        isReckoningTime={simState.isReckoningTime}
        isEarlyBirdHour={simState.isEarlyBirdHour}
        isFloatPlus={monetization.isFloatPlus}
        onAdvanceTo8PM={onAdvanceTo8PM}
        onAdvanceTo6PM={onAdvanceTo6PM}
        onOpenReckoning={onOpenReckoning}
      />

      <div className="flex items-center justify-between gap-2 px-1">
        <div
          className="flex-1 grid gap-1"
          style={{ gridTemplateColumns: `repeat(${Math.max(10, picks.length)}, minmax(0, 1fr))` }}
        >
          {picks.map((p, idx) => {
            let bg = 'bg-white/15';
            if (p.is_popped) bg = 'bg-[#FF4D2D]';
            else if (p.is_saved) bg = 'bg-emerald-400';
            else if (idx === activeIndex) bg = 'bg-amber-400';
            else if (p.is_wildcard) bg = 'bg-amber-300/45';

            return (
              <button
                key={p.id}
                type="button"
                onClick={() => setActiveIndex(idx)}
                className={`h-1.5 rounded-full transition-all ${bg}`}
                title={`Pick #${idx + 1}${p.is_wildcard ? ' (Wildcard)' : ''}`}
              />
            );
          })}
        </div>

        {monetization.isFloatPlus ? (
          <button
            type="button"
            disabled={!canRewind}
            onClick={handleRewind}
            className="inline-flex items-center gap-1 px-2.5 py-1 rounded-full bg-white/[0.08] disabled:opacity-35 text-amber-200 text-[10px] font-bold uppercase tracking-wider border border-white/10 transition"
          >
            <RotateCcw className="w-3 h-3" />
            <span>{monetization.rewindsUsedOnDay?.[simState.dayNumber] ? 'Used' : 'Rewind'}</span>
          </button>
        ) : (
          poppedCountToday > 0 && (
            <button
              type="button"
              onClick={onOpenStore}
              className="inline-flex items-center gap-1 px-2.5 py-1 rounded-full bg-amber-400/15 text-amber-300 text-[10px] font-bold uppercase tracking-wider border border-amber-400/30 transition"
            >
              <RotateCcw className="w-3 h-3" />
              <span>Rewind</span>
            </button>
          )
        )}
      </div>

      {loading ? (
        <div className="rounded-3xl p-12 bg-[#111622] border border-white/10 text-center space-y-3">
          <div className="w-8 h-8 rounded-full border-2 border-amber-400 border-t-transparent animate-spin mx-auto" />
          <p className="text-xs font-bold uppercase tracking-widest text-slate-400">
            Loading today’s balloons...
          </p>
        </div>
      ) : !allDecided && candidateProfile ? (
        <BalloonCard
          viewer={currentUser}
          profile={candidateProfile}
          pick={currentPick}
          pickIndex={activeIndex}
          totalPicks={picks.length}
          onDecide={handleDecision}
          onReportBlock={handleReportBlock}
        />
      ) : (
        <div className="rounded-3xl p-8 bg-[#111622] border border-white/10 text-center space-y-5 shadow-xl">
          <div className="w-14 h-14 rounded-2xl bg-emerald-500/15 border border-emerald-400/30 text-emerald-300 flex items-center justify-center mx-auto">
            <CheckCircle2 className="w-8 h-8" />
          </div>
          <div className="space-y-1.5 max-w-md mx-auto">
            <h2 className="text-2xl font-extrabold tracking-tight text-white">
              {picks.length === 0
                ? 'No New Balloons in Pool Yet'
                : `All ${picks.length} Balloons Decided`}
            </h2>
            <p className="text-sm text-slate-300 leading-relaxed">
              {picks.length === 0
                ? 'Invite more members or wait for today’s pool refresh.'
                : `You popped ${poppedCountToday} and left ${floatedCountToday} floating for Day ${simState.dayNumber}.`}
            </p>
          </div>
          <div className="flex flex-wrap items-center justify-center gap-3 pt-2">
            <button
              type="button"
              onClick={monetization.isFloatPlus ? onAdvanceTo6PM : onAdvanceTo8PM}
              className="px-5 py-3 rounded-2xl bg-gradient-to-r from-[#FF4D2D] to-orange-500 text-white text-xs font-black uppercase tracking-wider transition"
            >
              {monetization.isFloatPlus ? 'Run 6:00 PM Reckoning' : 'Run 8:00 PM Reckoning'}
            </button>
            <button
              type="button"
              onClick={onAdvanceNewDay}
              className="px-5 py-3 rounded-2xl bg-white/10 hover:bg-white/15 text-white text-xs font-bold uppercase tracking-wider border border-white/10 transition"
            >
              Next Day (10 Picks)
            </button>
          </div>
        </div>
      )}
    </div>
  );
}

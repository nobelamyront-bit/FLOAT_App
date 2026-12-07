import { useEffect, useState } from 'react';
import { Bell, Clock, Heart, X } from 'lucide-react';
import { DataService } from '../../services/dataService';
import { SoundService } from '../../services/soundService';
import { SupabaseService } from '../../services/supabaseService';
import type { BackendMode, Profile, ReckoningItem, SimState } from '../../types';
import { formatDurationMs, getFallbackAvatar } from '../../utils/format';
import { CARD_SURFACE_STYLE } from '../../utils/styles';

interface ReckoningScreenProps {
  currentUser: Profile;
  backendMode: BackendMode;
  simState: SimState;
  onAdvanceTo8PM: () => void;
  onOpenMatchChat: (matchId: string) => void;
  onProfileMutated: () => void;
  onToast: (msg: string) => void;
}

export function ReckoningScreen({
  currentUser,
  backendMode,
  simState,
  onAdvanceTo8PM,
  onOpenMatchChat,
  onProfileMutated,
  onToast,
}: ReckoningScreenProps) {
  const [tick, setTick] = useState(0);
  const [nowMs, setNowMs] = useState(() => Date.now());
  const [queue, setQueue] = useState<ReckoningItem[]>([]);
  const [profilesMap, setProfilesMap] = useState<Record<string, Profile>>({});

  useEffect(() => {
    const interval = setInterval(() => setNowMs(Date.now()), 1000);
    return () => clearInterval(interval);
  }, []);

  useEffect(() => {
    let cancelled = false;
    async function load() {
      if (backendMode === 'sandbox') {
        if (cancelled) return;
        setQueue(DataService.getReckoningQueue(currentUser.id));
        setProfilesMap(DataService.getProfilesMap());
        return;
      }
      try {
        const items = await SupabaseService.getReckoningQueue(currentUser.id);
        const map = await SupabaseService.getProfilesMap(items.map((i) => i.suitor_id));
        if (cancelled) return;
        setQueue(items);
        setProfilesMap(map);
      } catch (err) {
        if (!cancelled) onToast((err as Error).message || 'Failed to load reckoning queue');
      }
    }
    load();
    return () => {
      cancelled = true;
    };
  }, [currentUser.id, backendMode, simState.isReckoningTime, simState.dayNumber, tick, onToast]);

  const pendingItems = queue.filter((q) => q.status === 'pending');
  const resolvedItems = queue.filter((q) => q.status !== 'pending');

  const handleResolve = async (itemId: string, decision: 'pop' | 'accept') => {
    if (decision === 'pop') {
      SoundService.playPop();
    } else {
      SoundService.playFloat();
    }

    if (backendMode === 'sandbox') {
      const { match } = DataService.resolveReckoningItem(itemId, decision);
      setTick((t) => t + 1);
      onProfileMutated();
      if (match) onOpenMatchChat(match.id);
      return;
    }

    try {
      const { match } = await SupabaseService.resolveReckoningItem(itemId, decision);
      setTick((t) => t + 1);
      onProfileMutated();
      if (match) onOpenMatchChat(match.id);
    } catch (err) {
      onToast((err as Error).message || 'Failed to resolve survivor');
    }
  };

  if (!simState.isReckoningTime && queue.length === 0) {
    return (
      <div className="max-w-xl mx-auto px-4 pt-8">
        <div
          className="rounded-[1.75rem] p-8 border border-white/[0.12] text-center space-y-5 shadow-[0_20px_50px_rgba(0,0,0,0.65)]"
          style={CARD_SURFACE_STYLE}
        >
          <div className="w-14 h-14 rounded-2xl bg-amber-400/15 border border-amber-400/30 text-amber-300 flex items-center justify-center mx-auto">
            <Bell className="w-7 h-7" />
          </div>
          <div className="space-y-2">
            <div className="text-[11px] font-extrabold uppercase tracking-[0.22em] text-amber-400">
              8:00 PM Reckoning Locked
            </div>
            <h2 className="text-2xl font-black tracking-tight text-white">
              The Reckoning Happens at 8:00 PM
            </h2>
            <p className="text-sm text-slate-300/90 max-w-md mx-auto leading-relaxed">
              Finish reviewing today’s 10 balloons, then jump the clock to 8:00 PM to see who didn’t pop you.
            </p>
          </div>
          <button
            type="button"
            onClick={onAdvanceTo8PM}
            className="px-6 py-3.5 rounded-2xl bg-gradient-to-r from-[#FF4D2D] to-orange-500 hover:brightness-110 text-white text-xs font-black uppercase tracking-wider shadow-lg shadow-[#FF4D2D]/25 transition"
          >
            Run 8:00 PM Reckoning Now
          </button>
        </div>
      </div>
    );
  }

  return (
    <div className="max-w-2xl mx-auto px-4 pt-5 space-y-5">
      <div
        className="text-white rounded-[1.75rem] p-6 shadow-[0_20px_50px_rgba(0,0,0,0.65)] border border-white/[0.12] flex flex-col sm:flex-row sm:items-center justify-between gap-4"
        style={CARD_SURFACE_STYLE}
      >
        <div>
          <div className="text-[11px] font-bold uppercase tracking-[0.22em] text-amber-400">
            8:00 PM Reckoning • Day {simState.dayNumber}
          </div>
          <h1 className="text-2xl font-black tracking-tight mt-1 text-white">
            {pendingItems.length} Survivor{pendingItems.length === 1 ? '' : 's'} Left You Floating
          </h1>
          <p className="text-xs text-slate-300 mt-1">
            You have 24 hours to POP or ACCEPT each survivor before their balloon drifts away.
          </p>
        </div>
        <div className="px-4 py-2.5 rounded-2xl bg-emerald-500/15 border border-emerald-400/30 text-xs font-extrabold uppercase tracking-wider text-emerald-300 shrink-0 text-center">
          Mutual Float = Match
        </div>
      </div>

      {pendingItems.length > 0 ? (
        <div className="space-y-4">
          {pendingItems.map((item) => {
            const suitor = profilesMap[item.suitor_id];
            if (!suitor) return null;
            const remainingMs = Math.max(0, new Date(item.expires_at).getTime() - nowMs);
            const tags = [suitor.icebreaker_1, suitor.icebreaker_2, suitor.icebreaker_3].filter(
              Boolean
            );

            return (
              <div
                key={item.id}
                className="rounded-[1.75rem] border border-white/[0.12] shadow-[0_20px_50px_rgba(0,0,0,0.65)] overflow-hidden"
                style={CARD_SURFACE_STYLE}
              >
                <div className="bg-amber-400/10 border-b border-amber-400/20 px-5 py-3 flex flex-wrap items-center justify-between gap-2">
                  <div className="flex items-center gap-2 text-xs font-extrabold text-amber-200">
                    <Bell className="w-4 h-4 text-amber-400 shrink-0" />
                    <span>“{item.notification_text}”</span>
                  </div>
                  <div className="flex items-center gap-1.5 text-[11px] font-mono font-bold text-slate-200 bg-white/[0.06] px-2.5 py-1 rounded-full border border-white/10">
                    <Clock className="w-3.5 h-3.5 text-amber-400" />
                    <span>24h Window: {formatDurationMs(remainingMs)}</span>
                  </div>
                </div>

                <div className="p-5 sm:p-6 flex flex-col sm:flex-row gap-5">
                  <img
                    src={suitor.avatar_url}
                    alt={suitor.display_name}
                    onError={(e) => {
                      e.currentTarget.src = getFallbackAvatar(suitor.display_name, '400x400');
                    }}
                    className="w-full sm:w-36 h-44 sm:h-36 rounded-2xl object-cover object-top shrink-0 bg-slate-900 border border-white/10"
                  />

                  <div className="flex-1 space-y-3">
                    <div className="flex flex-wrap items-start justify-between gap-2">
                      <div>
                        <div className="flex flex-wrap items-center gap-2">
                          <h3 className="text-xl font-extrabold text-white">
                            {suitor.display_name}, {suitor.age}
                          </h3>
                          {item.is_fate_match && (
                            <span className="text-[10px] font-black uppercase tracking-wider px-2.5 py-0.5 rounded-full bg-amber-400 text-[#07090F]">
                              ✨ Wildcard Fate Match
                            </span>
                          )}
                          {item.is_mutual_float && !item.is_fate_match && (
                            <span className="text-[10px] font-black uppercase tracking-wider px-2.5 py-0.5 rounded-full bg-emerald-500/20 text-emerald-300 border border-emerald-400/30">
                              You Floated Too
                            </span>
                          )}
                        </div>
                        <p className="text-xs text-slate-400 font-medium">
                          {suitor.gender} • {suitor.sexuality} • {suitor.city}
                        </p>
                      </div>

                      <span className="inline-flex items-center gap-1 px-2.5 py-1 rounded-full bg-[#FF4D2D]/15 border border-[#FF4D2D]/35 text-[#FF7A63] text-xs font-extrabold">
                        💥 {suitor.is_ghost ? '?' : suitor.popped_count} Popped
                      </span>
                    </div>

                    <p className="text-sm text-slate-300/90 leading-relaxed">“{suitor.bio}”</p>

                    <div className="flex flex-wrap gap-1.5">
                      {tags.map((tag, i) => (
                        <span
                          key={i}
                          className="text-[11px] font-semibold px-3 py-1 rounded-full bg-white/[0.06] border border-white/[0.1] text-slate-200"
                        >
                          {tag}
                        </span>
                      ))}
                    </div>

                    <div className="pt-2 grid grid-cols-2 gap-3">
                      <button
                        type="button"
                        onClick={() => handleResolve(item.id, 'pop')}
                        className="py-3 px-4 rounded-2xl bg-[#FF4D2D] hover:bg-[#E63E20] text-white font-black text-xs uppercase tracking-wider transition flex items-center justify-center gap-1.5 shadow-[0_0_20px_rgba(255,77,45,0.28)]"
                      >
                        <X className="w-4 h-4 stroke-[2.75]" />
                        <span>POP</span>
                      </button>
                      <button
                        type="button"
                        onClick={() => handleResolve(item.id, 'accept')}
                        className="py-3 px-4 rounded-2xl bg-emerald-500/20 hover:bg-emerald-500/30 text-emerald-200 border border-emerald-400/50 font-black text-xs uppercase tracking-wider transition flex items-center justify-center gap-1.5"
                      >
                        <Heart className="w-4 h-4 fill-emerald-400 text-emerald-400" />
                        <span>Accept & Match</span>
                      </button>
                    </div>
                  </div>
                </div>
              </div>
            );
          })}
        </div>
      ) : (
        <div
          className="rounded-[1.75rem] p-8 border border-white/[0.12] text-center space-y-2 shadow-[0_20px_50px_rgba(0,0,0,0.65)]"
          style={CARD_SURFACE_STYLE}
        >
          <h3 className="text-lg font-extrabold text-white">No Pending Survivors Right Now</h3>
          <p className="text-sm text-slate-300/90">
            Check your Chats tab to message everyone you accepted, or start a new day for 10 fresh picks.
          </p>
        </div>
      )}

      {resolvedItems.length > 0 && (
        <div
          className="rounded-2xl p-4 border border-white/[0.1] space-y-2"
          style={CARD_SURFACE_STYLE}
        >
          <div className="text-[11px] font-extrabold uppercase tracking-wider text-slate-400">
            Settled in This Reckoning
          </div>
          <div className="divide-y divide-white/[0.07]">
            {resolvedItems.map((item) => {
              const suitor = profilesMap[item.suitor_id];
              return (
                <div key={item.id} className="py-2.5 flex items-center justify-between text-xs">
                  <span className="font-bold text-slate-200">{suitor?.display_name}</span>
                  <span
                    className={`font-extrabold uppercase tracking-wider px-2.5 py-0.5 rounded-full ${
                      item.status === 'accepted'
                        ? 'bg-emerald-500/20 text-emerald-300 border border-emerald-400/30'
                        : 'bg-[#FF4D2D]/20 text-[#FF7A63] border border-[#FF4D2D]/35'
                    }`}
                  >
                    {item.status === 'accepted' ? 'Matched' : 'Popped'}
                  </span>
                </div>
              );
            })}
          </div>
        </div>
      )}
    </div>
  );
}

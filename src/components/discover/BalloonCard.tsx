import { useEffect, useRef, useState } from 'react';
import { Flag, Shuffle, Sparkles, Users } from 'lucide-react';
import { POP_PARTICLES } from '../../constants/options';
import { SoundService } from '../../services/soundService';
import type { DailyPick, Profile } from '../../types';
import { getFallbackAvatar, haversineKm } from '../../utils/format';
import { CARD_SURFACE_STYLE } from '../../utils/styles';

interface BalloonCardProps {
  viewer: Profile;
  profile: Profile;
  pick: DailyPick | null;
  pickIndex: number;
  totalPicks: number;
  onDecide: (decision: 'pop' | 'float') => void;
  onReportBlock?: (targetUserId: string) => void;
}

export function BalloonCard({
  viewer,
  profile,
  pick,
  pickIndex,
  totalPicks,
  onDecide,
  onReportBlock,
}: BalloonCardProps) {
  const [animState, setAnimState] = useState<'idle' | 'popping' | 'floating'>('idle');
  const decisionTimerRef = useRef<ReturnType<typeof setTimeout> | null>(null);

  useEffect(() => {
    setAnimState('idle');
    return () => {
      if (decisionTimerRef.current) {
        clearTimeout(decisionTimerRef.current);
        decisionTimerRef.current = null;
      }
    };
  }, [profile?.id]);

  if (!profile) return null;

  const triggerPop = () => {
    if (animState !== 'idle') return;
    SoundService.playPop();
    setAnimState('popping');
    decisionTimerRef.current = setTimeout(() => {
      onDecide('pop');
    }, 430);
  };

  const triggerFloat = () => {
    if (animState !== 'idle') return;
    SoundService.playFloat();
    setAnimState('floating');
    decisionTimerRef.current = setTimeout(() => {
      onDecide('float');
    }, 520);
  };

  const tags = [profile.icebreaker_1, profile.icebreaker_2, profile.icebreaker_3]
    .filter(Boolean)
    .map((t) => t.split(' vs ')[0]);
  const isWildcard = Boolean(pick?.is_wildcard);
  const isSuperFloat = Boolean(pick?.is_super_float);
  const distanceKm = Math.max(
    1,
    Math.round(haversineKm(viewer.lat, viewer.lng, profile.lat, profile.lng))
  );

  return (
    <div className="relative space-y-6">
      {animState === 'popping' && (
        <div className="pointer-events-none absolute inset-0 z-30 flex items-center justify-center">
          <div className="w-28 h-28 rounded-full border-4 border-[#FF4D2D] animate-ping opacity-80" />
          {POP_PARTICLES.map((p, i) => (
            <span
              key={i}
              style={{
                backgroundColor: p.color,
                width: `${p.size}px`,
                height: `${p.size}px`,
                transform: `translate(${p.tx}, ${p.ty}) scale(0.2)`,
                opacity: 0,
                transition: 'transform 420ms cubic-bezier(0.16, 1, 0.3, 1), opacity 420ms ease-out',
              }}
              className="absolute rounded-full"
            />
          ))}
        </div>
      )}

      <div
        className={`rounded-[1.75rem] p-3 sm:p-3.5 border transition-all duration-500 ${
          isWildcard || isSuperFloat
            ? 'border-amber-400/70 shadow-[0_0_35px_rgba(251,191,36,0.16)]'
            : 'border-white/[0.12] shadow-[0_20px_50px_rgba(0,0,0,0.65)]'
        } ${
          animState === 'popping'
            ? 'scale-110 opacity-0 rotate-2'
            : animState === 'floating'
            ? '-translate-y-24 opacity-0 scale-95'
            : 'translate-y-0 scale-100 opacity-100'
        }`}
        style={CARD_SURFACE_STYLE}
      >
        <div className="relative h-72 sm:h-80 w-full rounded-[1.25rem] overflow-hidden bg-slate-900">
          <img
            src={profile.avatar_url}
            alt={profile.display_name}
            onError={(e) => {
              e.currentTarget.src = getFallbackAvatar(profile.display_name);
            }}
            className="w-full h-full object-cover object-top"
          />

          {onReportBlock && (
            <button
              type="button"
              onClick={() => onReportBlock(profile.id)}
              title="Report & Block User"
              className="absolute top-3 left-3 p-2 rounded-full bg-[#090D16]/75 hover:bg-rose-950/90 backdrop-blur-md border border-white/15 text-slate-300 hover:text-rose-300 transition"
            >
              <Flag className="w-3.5 h-3.5" />
            </button>
          )}

          <div className="absolute top-3 right-3 flex items-center gap-2">
            {isSuperFloat && (
              <span className="px-2.5 py-1 rounded-full bg-emerald-400 text-[#07090F] text-[10px] font-black uppercase tracking-wider flex items-center gap-1 shadow">
                <Sparkles className="w-3 h-3" />
                <span>Super Float</span>
              </span>
            )}
            {isWildcard && (
              <span className="px-2.5 py-1 rounded-full bg-amber-400 text-[#07090F] text-[10px] font-black uppercase tracking-wider flex items-center gap-1 shadow">
                <Shuffle className="w-3 h-3" />
                <span>Wildcard</span>
              </span>
            )}
            <span
              className="px-3 py-1 rounded-full bg-[#090D16]/75 backdrop-blur-md border border-white/15 text-slate-100 text-xs font-semibold flex items-center gap-1.5 shadow"
              title="Public Popped Count — total times this profile has been popped"
            >
              <Users className="w-3.5 h-3.5 text-slate-300" />
              <span>Popped Count: {profile.is_ghost ? '?' : profile.popped_count}</span>
            </span>
          </div>
        </div>

        <div className="px-2.5 sm:px-3 pt-4 pb-2 space-y-3">
          <div className="flex items-center justify-between gap-2">
            <div className="flex items-center gap-2">
              <h2 className="text-2xl sm:text-[26px] font-bold tracking-tight text-white">
                {profile.display_name},{' '}
                <span className="font-semibold text-white/95">{profile.age}</span>
              </h2>
              {profile.verification_status === 'verified' && (
              <span
                className="inline-flex items-center justify-center w-5 h-5 rounded-full bg-sky-500 text-white text-[11px] font-black shadow"
                title="Verified Member"
              >
                ✓
              </span>
              )}
            </div>

            <span className="text-[11px] font-semibold tracking-wider text-slate-400">
              {pickIndex + 1}/{totalPicks}
            </span>
          </div>

          <div className="text-xs text-slate-400 font-medium">
            {profile.city} • {distanceKm} km away • {profile.gender}
          </div>

          <p className="text-sm text-slate-300/90 leading-relaxed line-clamp-3">{profile.bio}</p>

          <div className="pt-1 flex flex-wrap items-center gap-2">
            {tags.map((tag, idx) => (
              <span
                key={idx}
                className="inline-flex items-center gap-1.5 text-xs font-medium px-3 py-1.5 rounded-full bg-white/[0.06] hover:bg-white/[0.1] border border-white/[0.1] text-slate-200 transition"
              >
                {idx === 0 && <span className="text-amber-400">☀️</span>}
                {idx === 1 && <span className="text-slate-300">🍴</span>}
                {idx === 2 && <span className="text-slate-200">🎲</span>}
                <span>{tag}</span>
              </span>
            ))}
          </div>
        </div>
      </div>

      <div className="relative pt-1 pb-2">
        <div className="flex items-center justify-around max-w-md mx-auto gap-4">
          <div className="relative flex flex-col items-center">
            <span
              aria-hidden="true"
              className="pointer-events-none absolute -left-3 top-3 w-3 h-3 rotate-12 bg-gradient-to-br from-[#FF4D2D] to-rose-700 opacity-85"
              style={{ clipPath: 'polygon(50% 0%, 100% 60%, 15% 100%)' }}
            />
            <span
              aria-hidden="true"
              className="pointer-events-none absolute -left-5 top-10 w-2.5 h-2.5 -rotate-12 bg-gradient-to-br from-orange-400 to-[#FF4D2D] opacity-75"
              style={{ clipPath: 'polygon(0% 15%, 100% 30%, 60% 100%)' }}
            />
            <span
              aria-hidden="true"
              className="pointer-events-none absolute -left-2 bottom-5 w-2 h-2 rotate-45 bg-[#FF4D2D] opacity-80"
              style={{ clipPath: 'polygon(50% 0%, 100% 100%, 0% 80%)' }}
            />

            <button
              type="button"
              disabled={animState !== 'idle'}
              onClick={triggerPop}
              style={{
                background:
                  'radial-gradient(circle at 50% 35%, rgba(255, 77, 45, 0.24), rgba(14, 17, 26, 0.95) 72%)',
                boxShadow:
                  '0 0 28px rgba(255, 77, 45, 0.35), inset 0 0 18px rgba(255, 77, 45, 0.22)',
              }}
              className="w-28 h-28 sm:w-32 sm:h-32 rounded-full border-2 border-[#FF4D2D]/85 hover:border-[#FF4D2D] active:scale-95 transition flex flex-col items-center justify-center gap-1 cursor-pointer"
            >
              <span className="text-2xl leading-none" role="img" aria-label="pop">
                💥
              </span>
              <span className="text-xs sm:text-sm font-extrabold tracking-[0.18em] text-white uppercase mt-0.5">
                POP
              </span>
            </button>
          </div>

          <div className="h-20 w-px bg-gradient-to-b from-transparent via-amber-300/35 to-transparent" />

          <div className="relative flex flex-col items-center">
            <span
              aria-hidden="true"
              className="pointer-events-none absolute -inset-2 rounded-full border border-emerald-400/25 -rotate-12"
            />
            <button
              type="button"
              disabled={animState !== 'idle'}
              onClick={triggerFloat}
              style={{
                background:
                  'radial-gradient(circle at 50% 35%, rgba(16, 185, 129, 0.24), rgba(14, 17, 26, 0.95) 72%)',
                boxShadow:
                  '0 0 28px rgba(16, 185, 129, 0.32), inset 0 0 18px rgba(16, 185, 129, 0.2)',
              }}
              className="w-28 h-28 sm:w-32 sm:h-32 rounded-full border-2 border-emerald-400/80 hover:border-emerald-300 active:scale-95 transition flex flex-col items-center justify-center gap-1 cursor-pointer"
            >
              <span className="text-2xl leading-none" role="img" aria-label="float">
                🎈
              </span>
              <span className="text-xs sm:text-sm font-extrabold tracking-[0.18em] text-white uppercase mt-0.5">
                FLOAT
              </span>
            </button>
          </div>
        </div>

        <div className="mt-5 flex items-center justify-center gap-3">
          <span className="h-px w-16 bg-gradient-to-r from-transparent to-amber-300/35" />
          <span className="text-[10px] font-semibold tracking-[0.28em] text-slate-400 uppercase">
            CHOOSE YOUR VIBE
          </span>
          <span className="h-px w-16 bg-gradient-to-l from-transparent to-amber-300/35" />
        </div>
      </div>
    </div>
  );
}

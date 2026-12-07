import { useEffect, useState } from 'react';
import type { BackendMode } from '../../types';

interface CountdownClockProps {
  backendMode: BackendMode;
  isReckoningTime: boolean;
  isEarlyBirdHour: boolean;
  isFloatPlus: boolean;
  onAdvanceTo8PM: () => void;
  onAdvanceTo6PM: () => void;
  onOpenReckoning: () => void;
}

export function CountdownClock({
  backendMode,
  isReckoningTime,
  isEarlyBirdHour,
  isFloatPlus,
  onAdvanceTo8PM,
  onAdvanceTo6PM,
  onOpenReckoning,
}: CountdownClockProps) {
  const [timeLeft, setTimeLeft] = useState({ hours: 8, minutes: 0, seconds: 0 });
  const targetHour = isFloatPlus ? 18 : 20;

  useEffect(() => {
    const computeRemaining = () => {
      const now = new Date();
      const target = new Date(now);
      target.setHours(targetHour, 0, 0, 0);
      if (now >= target) {
        target.setDate(target.getDate() + 1);
      }
      const diffMs = Math.max(0, target.getTime() - now.getTime());
      const totalSec = Math.floor(diffMs / 1000);
      setTimeLeft({
        hours: Math.floor(totalSec / 3600),
        minutes: Math.floor((totalSec % 3600) / 60),
        seconds: totalSec % 60,
      });
    };

    computeRemaining();
    const timer = setInterval(computeRemaining, 1000);
    return () => clearInterval(timer);
  }, [targetHour]);

  const pad = (n: number) => String(n).padStart(2, '0');
  const displayClock = isReckoningTime
    ? '00:00:00'
    : `${pad(timeLeft.hours)}:${pad(timeLeft.minutes)}:${pad(timeLeft.seconds)}`;

  return (
    <div className="relative pt-1 pb-2 text-center select-none">
      {/* Subtle curved glowing arc behind clock */}
      <div
        aria-hidden="true"
        className="pointer-events-none mx-auto w-full max-w-xl h-28 rounded-t-full border-t border-amber-400/35 blur-[0.5px] flex flex-col items-center justify-center relative"
        style={{
          background:
            'radial-gradient(ellipse at 50% 10%, rgba(251, 146, 60, 0.22), rgba(15, 23, 42, 0) 72%)',
        }}
      >
        <div className="text-[10px] sm:text-[11px] font-semibold tracking-[0.38em] text-amber-100/80 uppercase">
          {isReckoningTime
            ? isEarlyBirdHour
              ? '6:00 PM EARLY BIRD LIVE'
              : 'RECKONING IS LIVE'
            : 'TIME LEFT'}
        </div>

        <div
          className="font-mono text-4xl sm:text-5xl font-black tracking-[0.08em] tabular-nums mt-1 bg-gradient-to-b from-amber-200 via-orange-400 to-amber-500 bg-clip-text text-transparent"
          style={{
            filter: 'drop-shadow(0 0 18px rgba(251, 146, 60, 0.45))',
          }}
        >
          {displayClock}
        </div>
      </div>

      {/* Horizontal divider line with centered label */}
      <div className="mt-1 flex items-center justify-center gap-3">
        <span className="h-px flex-1 max-w-[120px] bg-gradient-to-r from-transparent via-amber-400/40 to-amber-300/60" />
        <span className="text-[10px] sm:text-[11px] font-semibold tracking-[0.26em] text-amber-100/75 uppercase">
          {isReckoningTime
            ? 'SURVIVORS AWAIT YOUR DECISION'
            : isFloatPlus
            ? 'EARLY BIRD • LET THE CONNECTION BEGIN'
            : 'LET THE CONNECTION BEGIN'}
        </span>
        <span className="h-px flex-1 max-w-[120px] bg-gradient-to-l from-transparent via-amber-400/40 to-amber-300/60" />
      </div>

      {/* Compact quick-trigger strip for testing */}
      <div className="mt-2.5 flex items-center justify-center gap-2">
        {!isReckoningTime ? (
          <button
            type="button"
            onClick={isFloatPlus ? onAdvanceTo6PM : onAdvanceTo8PM}
            className="text-[10px] font-bold uppercase tracking-[0.18em] px-3 py-1 rounded-full bg-white/[0.06] hover:bg-white/[0.12] text-amber-200/90 border border-amber-300/20 transition"
          >
            {backendMode === 'cloud'
              ? isFloatPlus
                ? 'Check 6:00 PM Early Bird'
                : 'Check 8:00 PM Reckoning'
              : isFloatPlus
              ? 'Simulate 6:00 PM Reckoning'
              : 'Simulate 8:00 PM Reckoning'}
          </button>
        ) : (
          <button
            type="button"
            onClick={onOpenReckoning}
            className="text-[10px] font-bold uppercase tracking-[0.18em] px-3.5 py-1 rounded-full bg-gradient-to-r from-[#FF4D2D] to-orange-500 text-white shadow-sm transition"
          >
            View Reckoning Survivors →
          </button>
        )}
      </div>
    </div>
  );
}

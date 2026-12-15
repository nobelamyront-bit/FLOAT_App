import { useEffect, useState } from 'react';
import { FloatBrandLogo } from './FloatBrandLogo';

interface SplashScreenProps {
  onComplete: () => void;
}

export function SplashScreen({ onComplete }: SplashScreenProps) {
  const [exiting, setExiting] = useState(false);

  useEffect(() => {
    const exitTimer = setTimeout(() => setExiting(true), 2050);
    const doneTimer = setTimeout(() => onComplete(), 2550);
    return () => {
      clearTimeout(exitTimer);
      clearTimeout(doneTimer);
    };
  }, [onComplete]);

  return (
    <div
      className={`fixed inset-0 z-50 bg-[#030407] flex flex-col items-center justify-center px-6 transition-opacity duration-500 ${
        exiting ? 'opacity-0 pointer-events-none' : 'opacity-100'
      }`}
      style={{
        background:
          'radial-gradient(circle at 50% 45%, rgba(231, 198, 156, 0.11), rgba(3, 4, 7, 1) 60%), #030407',
      }}
    >
      <div className="flex flex-col items-center text-center space-y-6 animate-fade-in">
        <FloatBrandLogo className="w-36 h-44 sm:w-44 sm:h-52" glow />

        <div className="space-y-2">
          <h1 className="text-3xl sm:text-4xl font-black tracking-[0.38em] text-[#F7E4CA] pl-[0.38em]">
            FLOAT
          </h1>
          <p className="text-[10px] sm:text-xs font-semibold tracking-[0.32em] text-amber-200/55 uppercase">
            MEET • CONNECT • BELONG
          </p>
        </div>
      </div>

    </div>
  );
}

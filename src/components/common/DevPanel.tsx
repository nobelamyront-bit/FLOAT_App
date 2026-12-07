import { useState } from 'react';
import { Clock, RefreshCw, Terminal } from 'lucide-react';
import { DataService } from '../../services/dataService';
import type { Profile, SimState, SimTriggerAction } from '../../types';

interface DevPanelProps {
  currentUser: Profile | null;
  simState: SimState;
  onSwitchUser: (userId: string) => void;
  onTriggerSim: (action: SimTriggerAction) => void;
  onResetSeed: () => void;
}

export function DevPanel({
  currentUser,
  simState,
  onSwitchUser,
  onTriggerSim,
  onResetSeed,
}: DevPanelProps) {
  const [isOpen, setIsOpen] = useState(false);
  const profiles = DataService.getProfiles();

  return (
    <div className="fixed bottom-24 right-4 sm:bottom-5 sm:right-5 z-50 font-sans">
      {isOpen ? (
        <div className="w-80 rounded-2xl bg-[#0F172A] text-[#FAF8F5] shadow-2xl border border-slate-700/80 p-4 space-y-3.5">
          <div className="flex items-center justify-between border-b border-slate-800 pb-2.5">
            <div className="flex items-center gap-2 text-xs font-bold uppercase tracking-widest text-amber-400">
              <Terminal className="w-3.5 h-3.5" />
              <span>FLOAT Sandbox / Dev</span>
            </div>
            <button
              type="button"
              onClick={() => setIsOpen(false)}
              className="text-xs text-slate-400 hover:text-white px-2 py-0.5 rounded"
            >
              Hide
            </button>
          </div>

          <div className="space-y-1">
            <label className="block text-[11px] uppercase tracking-wider text-slate-400 font-semibold">
              Active User Switcher ({profiles.length} seeded)
            </label>
            <select
              value={currentUser?.id || ''}
              onChange={(e) => onSwitchUser(e.target.value)}
              className="w-full bg-slate-900 border border-slate-700 rounded-xl px-3 py-2 text-xs text-white focus:outline-none focus:border-[#FF4D2D]"
            >
              <option value="">— Signed Out (Login Screen) —</option>
              {profiles.map((p) => (
                <option key={p.id} value={p.id}>
                  {p.display_name} ({p.age}, {p.city.split(',')[0]}) • 💥 {p.popped_count}
                </option>
              ))}
            </select>
          </div>

          <div className="grid grid-cols-2 gap-2 pt-1">
            <button
              type="button"
              onClick={() => onTriggerSim('8PM')}
              className="flex items-center justify-center gap-1.5 bg-[#FF4D2D] hover:bg-[#E63E20] text-white text-xs font-bold py-2 px-2.5 rounded-xl transition"
            >
              <Clock className="w-3.5 h-3.5" />
              <span>Advance 8PM</span>
            </button>
            <button
              type="button"
              onClick={() => onTriggerSim('NEW_DAY')}
              className="flex items-center justify-center gap-1.5 bg-slate-800 hover:bg-slate-700 text-slate-200 text-xs font-semibold py-2 px-2.5 rounded-xl border border-slate-700 transition"
            >
              <RefreshCw className="w-3.5 h-3.5" />
              <span>Day {simState.dayNumber + 1}</span>
            </button>
          </div>

          <div className="flex items-center justify-between text-[11px] text-slate-400 pt-1 border-t border-slate-800">
            <span>
              Day {simState.dayNumber} • {simState.isReckoningTime ? '8PM Reckoning' : 'Morning Pop'}
            </span>
            <button
              type="button"
              onClick={onResetSeed}
              className="text-rose-400 hover:text-rose-300 underline"
            >
              Reset DB
            </button>
          </div>
        </div>
      ) : (
        <button
          type="button"
          onClick={() => setIsOpen(true)}
          className="flex items-center gap-2 bg-[#0F172A] hover:bg-slate-800 text-[#FAF8F5] text-xs font-bold px-3.5 py-2.5 rounded-full shadow-lg border border-slate-700 transition"
        >
          <Terminal className="w-3.5 h-3.5 text-[#FF4D2D]" />
          <span>Dev Panel</span>
        </button>
      )}
    </div>
  );
}

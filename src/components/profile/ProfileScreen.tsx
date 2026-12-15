import { useEffect, useState } from 'react';
import { Eye, EyeOff, LogOut, Settings, Shield } from 'lucide-react';
import { DataService } from '../../services/dataService';
import { SupabaseService } from '../../services/supabaseService';
import type { BackendMode, MonetizationSummary, Profile } from '../../types';
import { getFallbackAvatar } from '../../utils/format';
import { CARD_SURFACE_STYLE } from '../../utils/styles';

interface ProfileScreenProps {
  currentUser: Profile;
  backendMode: BackendMode;
  monetization: MonetizationSummary;
  onEditProfile: () => void;
  onOpenSettings: () => void;
  onOpenStore: () => void;
  onSignOut: () => void;
  onProfileMutated: () => void;
  onToast: (msg: string) => void;
}

export function ProfileScreen({
  currentUser,
  backendMode,
  monetization,
  onEditProfile,
  onOpenSettings,
  onOpenStore,
  onSignOut,
  onProfileMutated,
  onToast,
}: ProfileScreenProps) {
  const [whoPoppedMe, setWhoPoppedMe] = useState<
    Array<{ id: string; popper: Profile; popped_at: string }>
  >([]);

  useEffect(() => {
    let cancelled = false;
    async function loadPopLog() {
      if (backendMode === 'sandbox') {
        if (!cancelled) setWhoPoppedMe(DataService.getWhoPoppedMe(currentUser.id));
        return;
      }
      if (!monetization.isFloatPlus) {
        if (!cancelled) setWhoPoppedMe([]);
        return;
      }
      const list = await SupabaseService.getWhoPoppedMe(currentUser.id);
      if (!cancelled) setWhoPoppedMe(list);
    }
    loadPopLog();
    return () => {
      cancelled = true;
    };
  }, [currentUser.id, backendMode, monetization.isFloatPlus]);

  const tags = [
    currentUser.icebreaker_1,
    currentUser.icebreaker_2,
    currentUser.icebreaker_3,
  ].filter(Boolean);

  const handleToggleGhost = async () => {
    if (!monetization.isFloatPlus) {
      onToast('Ghost Float requires FLOAT+ subscription.');
      return;
    }
    if (backendMode === 'sandbox') {
      const updated = DataService.toggleGhostFloat(currentUser.id);
      onProfileMutated();
      onToast(
        updated.isGhostActive
          ? '👻 Ghost Float ON: Your public Popped Count now displays "?" for 7 days.'
          : 'Ghost Float OFF: Public Popped Count visible again.'
      );
      return;
    }

    try {
      await SupabaseService.toggleGhostFloat();
      onProfileMutated();
      onToast('Ghost Float privacy updated.');
    } catch (err) {
      onToast((err as Error).message || 'Failed to update Ghost Float');
    }
  };

  return (
    <div className="max-w-2xl mx-auto px-4 pt-5 space-y-5">
      <div
        className="rounded-[1.75rem] p-5 sm:p-6 border border-white/[0.12] shadow-[0_20px_50px_rgba(0,0,0,0.65)] space-y-5"
        style={CARD_SURFACE_STYLE}
      >
        <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4">
          <div className="flex items-center gap-4">
            <img
              src={currentUser.avatar_url}
              alt={currentUser.display_name}
              onError={(e) => {
                e.currentTarget.src = getFallbackAvatar(currentUser.display_name, '200x200');
              }}
              className="w-16 h-16 rounded-2xl object-cover object-top bg-slate-800 border border-white/15"
            />
            <div>
              <div className="flex flex-wrap items-center gap-2">
                <h2 className="text-xl font-black text-white">
                  {currentUser.display_name}, {currentUser.age}
                </h2>
                {currentUser.verification_status === 'verified' && (
                  <span className="inline-flex h-5 w-5 items-center justify-center rounded-full bg-sky-500 text-[11px] font-black text-white" title="Photo verified">✓</span>
                )}
                {monetization.isFloatPlus && (
                  <span className="px-2.5 py-0.5 rounded-full bg-amber-400 text-[#07090F] text-[10px] font-black uppercase tracking-wider">
                    FLOAT+ Member
                  </span>
                )}
              </div>
              <p className="text-xs text-slate-400 mt-0.5">
                {currentUser.gender} • {currentUser.sexuality} • {currentUser.city}
              </p>
              <div className="flex flex-wrap items-center gap-3 mt-2 text-xs font-extrabold">
                <span className="text-[#FF7A63]">
                  💥 Popped Count:{' '}
                  {currentUser.is_ghost
                    ? `? (Actual: ${currentUser.popped_count})`
                    : currentUser.popped_count}
                </span>
                <span className="text-amber-300">🫧 Wallet: {monetization.bubbles} Bubbles</span>
                {monetization.isPopShieldActive && (
                  <span className="inline-flex items-center gap-1 text-emerald-300">
                    <Shield className="w-3.5 h-3.5" />
                    <span>Pop Shield Active</span>
                  </span>
                )}
              </div>
            </div>
          </div>

          <div className="flex flex-wrap items-center gap-2 self-start sm:self-center">
            <button
              type="button"
              onClick={onOpenSettings}
              className="inline-flex items-center gap-1.5 px-4 py-2.5 rounded-2xl bg-white/[0.06] hover:bg-white/[0.12] border border-white/15 text-xs font-bold text-white transition"
            >
              <Settings className="w-3.5 h-3.5" />
              <span>Settings</span>
            </button>
            <button
              type="button"
              onClick={onEditProfile}
              className="px-4 py-2.5 rounded-2xl bg-white/[0.06] hover:bg-white/[0.12] border border-white/15 text-xs font-bold text-white transition"
            >
              Edit Bio & Tags
            </button>
            <button
              type="button"
              onClick={onSignOut}
              className="inline-flex items-center gap-1.5 px-4 py-2.5 rounded-2xl bg-[#FF4D2D]/15 hover:bg-[#FF4D2D]/25 border border-[#FF4D2D]/35 text-xs font-bold text-[#FF7A63] transition"
            >
              <LogOut className="w-3.5 h-3.5" />
              <span>Sign Out</span>
            </button>
          </div>
        </div>

        <div className="pt-4 border-t border-white/[0.08] space-y-3">
          <p className="text-sm text-slate-300 leading-relaxed">{currentUser.bio}</p>
          {(currentUser.photo_urls?.length || 0) > 0 && (
            <div className="grid grid-cols-5 gap-2">
              {(currentUser.photo_urls || [currentUser.avatar_url]).slice(0, 5).map((photo, index) => (
                <button key={`${photo}-${index}`} type="button" className="aspect-[4/5] overflow-hidden rounded-xl border border-white/10 bg-slate-900" title="View photo">
                  <img src={photo} alt={`${currentUser.display_name} photo ${index + 1}`} className="h-full w-full object-cover" />
                </button>
              ))}
            </div>
          )}
          <div className="flex flex-wrap gap-2">
            {tags.map((tag) => (
              <span
                key={tag}
                className="text-xs font-semibold px-3 py-1.5 rounded-full bg-white/[0.06] border border-white/[0.1] text-slate-200"
              >
                {tag}
              </span>
            ))}
          </div>
        </div>

        {monetization.isFloatPlus && (
          <div className="pt-2 flex items-center justify-between gap-3 border-t border-white/[0.08]">
            <div className="text-xs text-slate-300">
              <strong className="text-white">Ghost Float Privacy:</strong>{' '}
              {monetization.isGhostActive ? 'Public Popped Count masked as "?"' : 'Visible to others'}
            </div>
            <button
              type="button"
              onClick={handleToggleGhost}
              className={`px-3.5 py-2 rounded-xl text-xs font-extrabold uppercase tracking-wider border transition flex items-center gap-1.5 ${
                monetization.isGhostActive
                  ? 'bg-emerald-500 text-[#07090F] border-emerald-400'
                  : 'bg-white/[0.07] hover:bg-white/[0.12] text-white border-white/15'
              }`}
            >
              <EyeOff className="w-3.5 h-3.5" />
              <span>{monetization.isGhostActive ? 'ON (?)' : 'Turn On'}</span>
            </button>
          </div>
        )}
      </div>

      <div
        className="rounded-[1.75rem] p-6 border border-white/[0.12] shadow-[0_20px_50px_rgba(0,0,0,0.65)] space-y-4"
        style={CARD_SURFACE_STYLE}
      >
        <div className="flex items-center justify-between">
          <div className="flex items-center gap-2">
            <Eye className="w-4 h-4 text-[#FF4D2D]" />
            <h3 className="text-base font-black text-white">Secret Log: Who Popped You</h3>
          </div>
          <span className="text-[11px] font-bold uppercase tracking-wider px-2.5 py-1 rounded-full bg-white/[0.07] text-amber-300 border border-white/10">
            FLOAT+ Exclusive
          </span>
        </div>

        {monetization.isFloatPlus ? (
          whoPoppedMe.length > 0 ? (
            <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
              {whoPoppedMe.map((entry) => (
                <div
                  key={entry.id}
                  className="flex items-center gap-3 p-3 rounded-2xl bg-white/[0.04] border border-white/[0.08]"
                >
                  <img
                    src={entry.popper.avatar_url}
                    alt={entry.popper.display_name}
                    onError={(e) => {
                      e.currentTarget.src = getFallbackAvatar(entry.popper.display_name, '200x200');
                    }}
                    className="w-11 h-11 rounded-full object-cover object-top bg-slate-800 border border-white/10"
                  />
                  <div className="min-w-0">
                    <div className="font-bold text-xs truncate text-white">
                      {entry.popper.display_name}, {entry.popper.age}
                    </div>
                    <div className="text-[11px] text-[#FF7A63] font-semibold">💥 Popped you</div>
                  </div>
                </div>
              ))}
            </div>
          ) : (
            <p className="text-xs text-slate-400">Nobody has popped your balloon yet.</p>
          )
        ) : (
          <div className="p-5 rounded-2xl bg-white/[0.03] border border-dashed border-white/15 flex flex-col sm:flex-row sm:items-center justify-between gap-3">
            <p className="text-xs text-slate-300">
              Subscribe to FLOAT+ to reveal everyone who popped your balloon.
            </p>
            <button
              type="button"
              onClick={onOpenStore}
              className="px-4 py-2 rounded-xl bg-amber-400 hover:bg-amber-300 text-[#07090F] text-xs font-black shrink-0 transition"
            >
              Open FLOAT+ Store
            </button>
          </div>
        )}
      </div>
    </div>
  );
}

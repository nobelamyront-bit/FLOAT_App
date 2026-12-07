import { Crown, EyeOff } from 'lucide-react';
import { DataService } from '../../services/dataService';
import { SupabaseService } from '../../services/supabaseService';
import type { BackendMode, BubblePerkType, MonetizationSummary, Profile, SimState } from '../../types';
import { CARD_SURFACE_STYLE } from '../../utils/styles';

interface PerksAndStoreScreenProps {
  currentUser: Profile;
  backendMode: BackendMode;
  simState: SimState;
  monetization: MonetizationSummary;
  onProfileMutated: () => void;
  onToast: (msg: string) => void;
}

export function PerksAndStoreScreen({
  currentUser,
  backendMode,
  simState,
  monetization,
  onProfileMutated,
  onToast,
}: PerksAndStoreScreenProps) {
  const handleBuyFloatPlus = async (plan: 'monthly' | 'quarterly') => {
    if (backendMode === 'sandbox') {
      DataService.simulatePurchaseFloatPlus(currentUser.id, plan);
      onProfileMutated();
      onToast(
        `Simulated Purchase: FLOAT+ (${plan === 'quarterly' ? '$24.99/qtr' : '$9.99/mo'}) unlocked!`
      );
      return;
    }

    try {
      const url = await SupabaseService.createCheckoutSession({
        productKey: plan === 'quarterly' ? 'float_plus_quarterly' : 'float_plus_monthly',
      });
      window.location.href = url;
    } catch (err) {
      onToast((err as Error).message || 'Unable to launch Paystack Checkout');
    }
  };

  const handleBuyBubbles = async (count: 5 | 15, priceLabel: string) => {
    if (backendMode === 'sandbox') {
      DataService.simulatePurchaseBubbles(currentUser.id, count);
      onProfileMutated();
      onToast(`Simulated Purchase: +${count} Bubbles (${priceLabel}) added to wallet!`);
      return;
    }

    try {
      const url = await SupabaseService.createCheckoutSession({
        productKey: count === 15 ? 'bubbles_15' : 'bubbles_5',
      });
      window.location.href = url;
    } catch (err) {
      onToast((err as Error).message || 'Unable to launch Paystack Checkout');
    }
  };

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

  const handleUseBubblePerk = async (perkType: BubblePerkType, label: string) => {
    if (backendMode === 'sandbox') {
      const res = DataService.spendBubblesForPerk(currentUser.id, perkType, simState.dayNumber);
      if (res.ok) {
        onProfileMutated();
        onToast(`Activated ${label}!`);
      } else {
        onToast(res.error);
      }
      return;
    }

    try {
      await SupabaseService.spendBubblesForPerk(perkType, simState.dayNumber);
      onProfileMutated();
      onToast(`Activated ${label}!`);
    } catch (err) {
      onToast((err as Error).message || 'Failed to activate perk');
    }
  };

  return (
    <div className="max-w-2xl mx-auto px-4 pt-5 space-y-5">
      <div
        className="text-white rounded-[1.75rem] p-6 shadow-[0_20px_50px_rgba(0,0,0,0.65)] border border-amber-400/25 space-y-5"
        style={CARD_SURFACE_STYLE}
      >
        <div className="flex flex-wrap items-start justify-between gap-4">
          <div>
            <div className="inline-flex items-center gap-1.5 text-[11px] font-black uppercase tracking-[0.22em] text-amber-400">
              <Crown className="w-3.5 h-3.5" />
              <span>Tier 1 • FLOAT+ Subscription</span>
            </div>
            <h3 className="text-xl font-black mt-1 text-white">
              Curiosity, ego & second chances — never extra picks.
            </h3>
          </div>
          {monetization.isFloatPlus && (
            <span className="px-3.5 py-1.5 rounded-full bg-emerald-500/20 border border-emerald-400/40 text-emerald-300 text-xs font-extrabold">
              ✓ Active Subscription
            </span>
          )}
        </div>

        <div className="grid grid-cols-1 sm:grid-cols-2 gap-3 text-xs">
          <div className="p-3.5 rounded-2xl bg-white/[0.04] border border-white/[0.08] space-y-1">
            <div className="font-extrabold text-amber-300">⏰ Early Bird (6PM)</div>
            <p className="text-slate-300/90 leading-relaxed">
              Unlock the 8:00 PM Reckoning 2 hours early at 6:00 PM.
            </p>
          </div>
          <div className="p-3.5 rounded-2xl bg-white/[0.04] border border-white/[0.08] space-y-1">
            <div className="font-extrabold text-amber-300">👻 Ghost Float</div>
            <p className="text-slate-300/90 leading-relaxed">
              Hide your public Popped Count for 7 days (displays “?”).
            </p>
          </div>
          <div className="p-3.5 rounded-2xl bg-white/[0.04] border border-white/[0.08] space-y-1">
            <div className="font-extrabold text-amber-300">↩️ 1 Daily Rewind</div>
            <p className="text-slate-300/90 leading-relaxed">
              Undo an accidental pop and re-inflate that balloon.
            </p>
          </div>
          <div className="p-3.5 rounded-2xl bg-white/[0.04] border border-white/[0.08] space-y-1">
            <div className="font-extrabold text-amber-300">👁️ See Who Popped You</div>
            <p className="text-slate-300/90 leading-relaxed">
              Access the secret log of everyone who popped you today on your Profile tab.
            </p>
          </div>
        </div>

        <div className="flex flex-wrap items-center gap-3 pt-1">
          <button
            type="button"
            onClick={() => handleBuyFloatPlus('monthly')}
            className="px-5 py-3 rounded-2xl bg-gradient-to-r from-[#FF4D2D] to-orange-500 hover:brightness-110 text-white text-xs font-black uppercase tracking-wider transition"
          >
            {backendMode === 'cloud' ? 'Subscribe • R179 / Month' : 'Simulate Purchase • $9.99 / Month'}
          </button>
          <button
            type="button"
            onClick={() => handleBuyFloatPlus('quarterly')}
            className="px-5 py-3 rounded-2xl bg-amber-400 hover:bg-amber-300 text-[#07090F] text-xs font-black uppercase tracking-wider transition"
          >
            {backendMode === 'cloud'
              ? 'Get 90 Days • R449 / Quarter'
              : 'Simulate Purchase • $24.99 / Quarter'}
          </button>

          {monetization.isFloatPlus && (
            <button
              type="button"
              onClick={handleToggleGhost}
              className={`px-4 py-3 rounded-2xl text-xs font-extrabold uppercase tracking-wider border transition flex items-center gap-2 ${
                monetization.isGhostActive
                  ? 'bg-emerald-500 text-[#07090F] border-emerald-400'
                  : 'bg-white/[0.07] hover:bg-white/[0.12] text-white border-white/15'
              }`}
            >
              <EyeOff className="w-4 h-4" />
              <span>{monetization.isGhostActive ? 'Ghost Float: ON (?)' : 'Enable Ghost Float (7d)'}</span>
            </button>
          )}
        </div>
      </div>

      <div
        className="rounded-[1.75rem] p-6 border border-white/[0.12] shadow-[0_20px_50px_rgba(0,0,0,0.65)] space-y-5"
        style={CARD_SURFACE_STYLE}
      >
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div>
            <div className="text-[11px] font-black uppercase tracking-[0.22em] text-amber-400">
              Tier 2 • Bubbles Currency ({monetization.bubbles} Available)
            </div>
            <h3 className="text-xl font-black mt-0.5 text-white">
              Spend Bubbles on Ego & Wildcard Boosts
            </h3>
          </div>
          <div className="flex flex-wrap gap-2">
            <button
              type="button"
              onClick={() => handleBuyBubbles(5, backendMode === 'cloud' ? 'R55' : '$2.99')}
              className="px-3.5 py-2 rounded-xl bg-white/[0.06] hover:bg-white/[0.12] text-amber-200 border border-amber-400/25 text-xs font-extrabold transition"
            >
              {backendMode === 'cloud' ? '+5 Bubbles (R55)' : '+5 Bubbles ($2.99)'}
            </button>
            <button
              type="button"
              onClick={() => handleBuyBubbles(15, backendMode === 'cloud' ? 'R129' : '$6.99')}
              className="px-3.5 py-2 rounded-xl bg-amber-400 hover:bg-amber-300 text-[#07090F] text-xs font-extrabold transition"
            >
              {backendMode === 'cloud' ? '+15 Bubbles (R129)' : '+15 Bubbles ($6.99)'}
            </button>
          </div>
        </div>

        <div className="grid grid-cols-1 sm:grid-cols-3 gap-3.5">
          <div className="p-4 rounded-2xl bg-white/[0.04] border border-white/[0.08] flex flex-col justify-between gap-4">
            <div className="space-y-1">
              <div className="flex items-center justify-between">
                <span className="font-extrabold text-sm text-white">Super Float</span>
                <span className="text-xs font-black text-amber-300">1 Bubble</span>
              </div>
              <p className="text-xs text-slate-300/85">
                Pin your profile to the #1 spot of 5 compatible users’ daily picks today.
              </p>
            </div>
            <button
              type="button"
              disabled={monetization.superFloatedOnDay?.[simState.dayNumber]}
              onClick={() => handleUseBubblePerk('super_float', 'Super Float (Pinned to 5 users)')}
              className="w-full py-2.5 rounded-xl bg-white/[0.1] hover:bg-white/[0.16] disabled:bg-emerald-500/25 disabled:text-emerald-300 text-white border border-white/15 text-xs font-bold uppercase tracking-wider transition"
            >
              {monetization.superFloatedOnDay?.[simState.dayNumber] ? '✓ Pinned Today' : 'Use 1 Bubble'}
            </button>
          </div>

          <div className="p-4 rounded-2xl bg-white/[0.04] border border-white/[0.08] flex flex-col justify-between gap-4">
            <div className="space-y-1">
              <div className="flex items-center justify-between">
                <span className="font-extrabold text-sm text-white">Pop Shield (24h)</span>
                <span className="text-xs font-black text-amber-300">2 Bubbles</span>
              </div>
              <p className="text-xs text-slate-300/85">
                Immune for 24 hours — nobody can increment your Popped Count.
              </p>
            </div>
            <button
              type="button"
              disabled={monetization.isPopShieldActive}
              onClick={() => handleUseBubblePerk('pop_shield', '24h Pop Shield')}
              className="w-full py-2.5 rounded-xl bg-white/[0.1] hover:bg-white/[0.16] disabled:bg-emerald-500/25 disabled:text-emerald-300 text-white border border-white/15 text-xs font-bold uppercase tracking-wider transition"
            >
              {monetization.isPopShieldActive ? '🛡️ Shield Active' : 'Use 2 Bubbles'}
            </button>
          </div>

          <div className="p-4 rounded-2xl bg-white/[0.04] border border-white/[0.08] flex flex-col justify-between gap-4">
            <div className="space-y-1">
              <div className="flex items-center justify-between">
                <span className="font-extrabold text-sm text-white">Wildcard Pass</span>
                <span className="text-xs font-black text-amber-300">3 Bubbles</span>
              </div>
              <p className="text-xs text-slate-300/85">
                Inject 5 extra out-of-type Wildcard profiles into today’s stack.
              </p>
            </div>
            <button
              type="button"
              disabled={monetization.wildcardPassOnDay?.[simState.dayNumber]}
              onClick={() => handleUseBubblePerk('wildcard_pass', 'Wildcard Pass (+5 Out-of-Type Picks)')}
              className="w-full py-2.5 rounded-xl bg-white/[0.1] hover:bg-white/[0.16] disabled:bg-emerald-500/25 disabled:text-emerald-300 text-white border border-white/15 text-xs font-bold uppercase tracking-wider transition"
            >
              {monetization.wildcardPassOnDay?.[simState.dayNumber]
                ? '✓ +5 Wildcards Added'
                : 'Use 3 Bubbles'}
            </button>
          </div>
        </div>
      </div>
    </div>
  );
}

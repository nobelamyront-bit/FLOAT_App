import { useMemo, useState, type FormEvent } from 'react';
import { ArrowRight, Lock, Mail, Sparkles } from 'lucide-react';
import { isSandboxEnabled, isSupabaseConfigured } from '../../lib/supabase';
import { DataService } from '../../services/dataService';
import { SupabaseService } from '../../services/supabaseService';
import { getFallbackAvatar } from '../../utils/format';
import { APP_BACKGROUND_STYLE, CARD_SURFACE_STYLE } from '../../utils/styles';
import { FloatBrandLogo } from '../common/FloatBrandLogo';

interface LoginScreenProps {
  onSelectSandboxUser: (userId: string) => void;
  onStartNewSandboxProfile: (name: string) => void;
  onCloudAuthenticated: () => void;
  onToast: (msg: string) => void;
}

export function LoginScreen({
  onSelectSandboxUser,
  onStartNewSandboxProfile,
  onCloudAuthenticated,
  onToast,
}: LoginScreenProps) {
  const [authTab, setAuthTab] = useState<'signin' | 'signup'>('signin');
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [loading, setLoading] = useState(false);
  const [newName, setNewName] = useState('');
  const seededProfiles = useMemo(
    () => (isSandboxEnabled ? DataService.getProfiles() : []),
    []
  );

  const handleCloudAuth = async (e: FormEvent) => {
    e.preventDefault();
    if (!email.trim() || !password.trim()) return;
    setLoading(true);
    try {
      if (authTab === 'signin') {
        await SupabaseService.signInWithPassword(email.trim(), password);
        onToast('Signed in!');
        onCloudAuthenticated();
      } else {
        const res = await SupabaseService.signUpWithPassword(email.trim(), password);
        if (res.session) {
          onToast('Account created! Complete your profile to enter FLOAT.');
          onCloudAuthenticated();
        } else {
          onToast('Check your email to confirm your account, then sign in.');
        }
      }
    } catch (err) {
      onToast((err as Error).message || 'Authentication failed');
    } finally {
      setLoading(false);
    }
  };

  const handleMagicLink = async () => {
    if (!email.trim()) {
      onToast('Enter your email address first.');
      return;
    }
    setLoading(true);
    try {
      await SupabaseService.signInWithMagicLink(email.trim());
      onToast('Magic login link sent! Check your inbox.');
    } catch (err) {
      onToast((err as Error).message || 'Failed to send magic link');
    } finally {
      setLoading(false);
    }
  };

  const handleCreateSandboxSubmit = (e: FormEvent) => {
    e.preventDefault();
    if (!newName.trim()) return;
    onStartNewSandboxProfile(newName.trim());
  };

  return (
    <div
      className="min-h-screen text-[#FAF8F5] flex flex-col justify-between p-6 md:p-10"
      style={APP_BACKGROUND_STYLE}
    >
      <header className="max-w-5xl w-full mx-auto flex items-center justify-between">
        <div className="flex items-center gap-3">
          <div className="w-10 h-10 rounded-full bg-[#090D16] border border-amber-300/25 flex items-center justify-center shadow-[0_0_18px_rgba(246,223,194,0.2)]">
            <FloatBrandLogo className="w-7 h-8" />
          </div>
          <div>
            <div className="font-black tracking-[0.26em] text-base sm:text-lg leading-none text-white">
              FLOAT
            </div>
            <div className="text-[9px] font-semibold tracking-[0.26em] text-slate-400 uppercase mt-1">
              MEET • CONNECT • BELONG
            </div>
          </div>
        </div>
        <span className="text-xs font-medium uppercase tracking-widest text-amber-200/75 hidden sm:inline">
          10 Profiles / Day • Zero Endless Swiping
        </span>
      </header>

      <main className="max-w-5xl w-full mx-auto my-8 grid grid-cols-1 lg:grid-cols-12 gap-8 items-start">
        <div className={`${isSandboxEnabled ? 'lg:col-span-5' : 'lg:col-span-6 lg:col-start-4'} space-y-6`}>
          <div className="inline-flex items-center gap-2 px-3 py-1 rounded-full bg-amber-400/10 border border-amber-400/25 text-xs font-semibold text-amber-300">
            <Sparkles className="w-3.5 h-3.5 text-[#FF4D2D]" />
            <span>Intentional Dating • 18+</span>
          </div>

          <h1 className="text-4xl sm:text-5xl font-extrabold tracking-tight leading-[1.08] text-white">
            Ten balloons a day. <br />
            <span className="bg-gradient-to-r from-[#FF4D2D] via-orange-400 to-amber-300 bg-clip-text text-transparent">
              Pop
            </span>{' '}
            or let them float.
          </h1>

          <p className="text-slate-300/90 text-base leading-relaxed">
            Every evening at <strong className="text-amber-300">8:00 PM</strong>, mutual floats connect.
            No infinite decks, no low-effort bios, and every rejection leaves a mark.
          </p>

          {isSupabaseConfigured && (
            <form
              onSubmit={handleCloudAuth}
              className="p-5 sm:p-6 rounded-[1.75rem] border border-white/[0.12] shadow-[0_20px_50px_rgba(0,0,0,0.65)] space-y-4"
              style={CARD_SURFACE_STYLE}
            >
              <div className="flex items-center justify-between">
                <div className="flex gap-1.5 bg-white/[0.05] p-1 rounded-xl">
                  <button
                    type="button"
                    onClick={() => setAuthTab('signin')}
                    className={`px-3 py-1.5 rounded-lg text-xs font-bold transition ${
                      authTab === 'signin'
                        ? 'bg-amber-400 text-[#07090F]'
                        : 'text-slate-300 hover:text-white'
                    }`}
                  >
                    Sign In
                  </button>
                  <button
                    type="button"
                    onClick={() => setAuthTab('signup')}
                    className={`px-3 py-1.5 rounded-lg text-xs font-bold transition ${
                      authTab === 'signup'
                        ? 'bg-amber-400 text-[#07090F]'
                        : 'text-slate-300 hover:text-white'
                    }`}
                  >
                    Create Account
                  </button>
                </div>
                <span className="text-[10px] font-bold uppercase tracking-wider text-emerald-300">
                  Live Supabase Auth
                </span>
              </div>

              <div className="space-y-3">
                <div className="relative">
                  <Mail className="w-4 h-4 text-slate-500 absolute left-3.5 top-3.5" />
                  <input
                    type="email"
                    required
                    value={email}
                    onChange={(e) => setEmail(e.target.value)}
                    placeholder="Email address..."
                    className="w-full rounded-2xl border border-white/15 bg-[#090D16] text-white placeholder-slate-500 pl-10 pr-4 py-3 text-sm focus:outline-none focus:border-amber-400/60"
                  />
                </div>
                <div className="relative">
                  <Lock className="w-4 h-4 text-slate-500 absolute left-3.5 top-3.5" />
                  <input
                    type="password"
                    required
                    minLength={6}
                    value={password}
                    onChange={(e) => setPassword(e.target.value)}
                    placeholder="Password (min 6 characters)..."
                    className="w-full rounded-2xl border border-white/15 bg-[#090D16] text-white placeholder-slate-500 pl-10 pr-4 py-3 text-sm focus:outline-none focus:border-amber-400/60"
                  />
                </div>
              </div>

              <div className="flex flex-col sm:flex-row gap-2">
                <button
                  type="submit"
                  disabled={loading}
                  className="flex-1 bg-gradient-to-r from-[#FF4D2D] to-orange-500 hover:brightness-110 disabled:opacity-40 text-white font-bold text-xs uppercase tracking-wider px-5 py-3.5 rounded-2xl transition flex items-center justify-center gap-1.5"
                >
                  <span>{loading ? 'Working...' : authTab === 'signin' ? 'Sign In' : 'Create Account'}</span>
                  <ArrowRight className="w-4 h-4" />
                </button>
                <button
                  type="button"
                  disabled={loading}
                  onClick={handleMagicLink}
                  className="px-4 py-3.5 rounded-2xl bg-white/[0.06] hover:bg-white/[0.12] border border-white/15 text-xs font-bold text-amber-200 transition"
                >
                  Magic Link
                </button>
              </div>
            </form>
          )}

          {isSandboxEnabled && (
            <form
              onSubmit={handleCreateSandboxSubmit}
              className="p-5 rounded-[1.75rem] border border-white/[0.12] shadow-[0_20px_50px_rgba(0,0,0,0.65)] space-y-3"
              style={CARD_SURFACE_STYLE}
            >
              <label className="block text-xs font-bold uppercase tracking-wider text-amber-300/90">
                Create Sandbox Profile (Local Testing)
              </label>
              <div className="flex gap-2">
                <input
                  type="text"
                  value={newName}
                  onChange={(e) => setNewName(e.target.value)}
                  placeholder="Enter your first name..."
                  className="flex-1 rounded-2xl border border-white/15 bg-[#090D16] text-white placeholder-slate-500 px-4 py-3 text-sm focus:outline-none focus:border-amber-400/60"
                />
                <button
                  type="submit"
                  disabled={!newName.trim()}
                  className="bg-white/10 hover:bg-white/15 disabled:opacity-40 text-white font-bold text-sm px-5 py-3 rounded-2xl transition flex items-center gap-1.5"
                >
                  <span>Start</span>
                  <ArrowRight className="w-4 h-4" />
                </button>
              </div>
            </form>
          )}
        </div>

        {isSandboxEnabled && (
          <div
            className="lg:col-span-7 rounded-[1.75rem] p-6 sm:p-7 border border-white/[0.12] shadow-[0_20px_50px_rgba(0,0,0,0.65)]"
            style={CARD_SURFACE_STYLE}
          >
            <div className="flex items-center justify-between mb-4">
              <div>
                <h2 className="text-lg font-bold text-white">Instant Sandbox Sign-In</h2>
                <p className="text-xs text-slate-400">
                  Pick any of the {seededProfiles.length} seeded members to test locally without Supabase Auth
                </p>
              </div>
              <span className="text-xs font-mono bg-white/[0.06] border border-white/10 px-2.5 py-1 rounded-lg text-amber-300">
                {seededProfiles.length} Seeded
              </span>
            </div>

            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3 max-h-[430px] overflow-y-auto pr-1">
              {seededProfiles.map((profile) => (
                <button
                  key={profile.id}
                  type="button"
                  onClick={() => onSelectSandboxUser(profile.id)}
                  className="group flex items-center gap-3.5 p-3 rounded-2xl border border-white/[0.08] hover:border-amber-400/50 bg-white/[0.03] hover:bg-white/[0.08] text-left transition"
                >
                  <img
                    src={profile.avatar_url}
                    alt={profile.display_name}
                    onError={(e) => {
                      e.currentTarget.src = getFallbackAvatar(profile.display_name, '200x200');
                    }}
                    className="w-12 h-12 rounded-full object-cover object-top shrink-0 bg-slate-800 border border-white/10"
                  />
                  <div className="min-w-0 flex-1">
                    <div className="flex items-center justify-between gap-1">
                      <span className="font-bold text-sm truncate text-white group-hover:text-amber-300 transition">
                        {profile.display_name}, {profile.age}
                      </span>
                      <span className="text-[11px] font-semibold text-[#FF7A63] shrink-0">
                        💥 {profile.is_ghost ? '?' : profile.popped_count}
                      </span>
                    </div>
                    <p className="text-xs text-slate-400 truncate">{profile.city}</p>
                    <p className="text-[11px] text-slate-500 truncate mt-0.5">
                      {profile.icebreaker_1}
                    </p>
                  </div>
                </button>
              ))}
            </div>
          </div>
        )}
      </main>

      <footer className="max-w-5xl w-full mx-auto text-xs text-slate-500 flex flex-wrap justify-between gap-2">
        <span>FLOAT • Production Ready (Supabase Auth/Postgres/Realtime + Paystack)</span>
        <span>{isSupabaseConfigured ? 'Connected to Supabase' : 'Local Sandbox Mode'}</span>
      </footer>
    </div>
  );
}

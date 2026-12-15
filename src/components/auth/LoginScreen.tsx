import { useState, type FormEvent } from 'react';
import { ArrowRight, Lock, Mail, Sparkles } from 'lucide-react';
import { isSupabaseConfigured } from '../../lib/supabase';
import { SupabaseService } from '../../services/supabaseService';
import { APP_BACKGROUND_STYLE, CARD_SURFACE_STYLE } from '../../utils/styles';
import { FloatBrandLogo } from '../common/FloatBrandLogo';

interface LoginScreenProps {
  onCloudAuthenticated: () => void;
  onToast: (msg: string) => void;
}

export function LoginScreen({
  onCloudAuthenticated,
  onToast,
}: LoginScreenProps) {
  const [authTab, setAuthTab] = useState<'signin' | 'signup'>('signin');
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [confirmPassword, setConfirmPassword] = useState('');
  const [acceptedTerms, setAcceptedTerms] = useState(false);
  const [showTerms, setShowTerms] = useState(false);
  const [loading, setLoading] = useState(false);

  const handleCloudAuth = async (e: FormEvent) => {
    e.preventDefault();
    if (!email.trim() || !password.trim()) return;
    if (password.length < 8) {
      onToast('Use at least 8 characters for your password.');
      return;
    }
    if (authTab === 'signup' && password !== confirmPassword) {
      onToast('Passwords do not match.');
      return;
    }
    if (authTab === 'signup' && !acceptedTerms) {
      onToast('Accept the Terms and Community Guidelines to create an account.');
      return;
    }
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
        <div className="lg:col-span-6 lg:col-start-4 space-y-6">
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
                    minLength={8}
                    value={password}
                    onChange={(e) => setPassword(e.target.value)}
                    placeholder="Password (min 8 characters)..."
                    className="w-full rounded-2xl border border-white/15 bg-[#090D16] text-white placeholder-slate-500 pl-10 pr-4 py-3 text-sm focus:outline-none focus:border-amber-400/60"
                  />
                </div>
                {authTab === 'signup' && (
                  <>
                    <div className="relative">
                      <Lock className="w-4 h-4 text-slate-500 absolute left-3.5 top-3.5" />
                      <input
                        type="password"
                        required
                        minLength={8}
                        value={confirmPassword}
                        onChange={(e) => setConfirmPassword(e.target.value)}
                        placeholder="Confirm password..."
                        className="w-full rounded-2xl border border-white/15 bg-[#090D16] text-white placeholder-slate-500 pl-10 pr-4 py-3 text-sm focus:outline-none focus:border-amber-400/60"
                      />
                    </div>
                    <label className="flex items-start gap-3 text-xs text-slate-300">
                      <input
                        type="checkbox"
                        checked={acceptedTerms}
                        onChange={(e) => setAcceptedTerms(e.target.checked)}
                        className="mt-0.5 h-4 w-4 accent-amber-400"
                      />
                      <span>
                        I am 18 or older and agree to the{' '}
                        <button type="button" onClick={() => setShowTerms(true)} className="font-bold text-amber-300 underline">
                          Terms, Privacy Policy, and Community Guidelines
                        </button>.
                      </span>
                    </label>
                  </>
                )}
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

        </div>
      </main>

      <footer className="max-w-5xl w-full mx-auto text-xs text-slate-500 flex flex-wrap justify-between gap-2">
        <span>FLOAT • Production Ready (Supabase Auth/Postgres/Realtime + Paystack)</span>
        <span>{isSupabaseConfigured ? 'Connected to Supabase' : 'Local Sandbox Mode'}</span>
      </footer>
      {showTerms && (
        <div className="fixed inset-0 z-[70] flex items-end sm:items-center justify-center bg-black/75 p-3 backdrop-blur-sm">
          <div className="max-h-[86vh] w-full max-w-2xl overflow-hidden rounded-[1.75rem] border border-white/15 bg-[#090D16] shadow-2xl">
            <div className="flex items-center justify-between border-b border-white/10 px-5 py-4">
              <h2 className="text-lg font-black text-white">Terms & Community Standards</h2>
              <button type="button" onClick={() => setShowTerms(false)} className="rounded-full px-3 py-1.5 text-sm text-slate-300 hover:bg-white/10">Close</button>
            </div>
            <div className="max-h-[65vh] space-y-4 overflow-y-auto px-5 py-5 text-sm leading-relaxed text-slate-300">
              <p><strong className="text-white">Effective date:</strong> December 15, 2026.</p>
              <p>FLOAT is an intentional dating and social matching application for adults 18 and older. By creating an account, you agree to these Terms, the Privacy Policy, and all community rules. If you do not agree, do not use FLOAT.</p>
              <h3 className="font-black text-white">1. Eligibility and Account Responsibility</h3>
              <p>You must be at least 18, provide accurate information, maintain only one account, and keep login credentials secure. We may suspend accounts that are shared, fake, underage, compromised, or unlawful. You are responsible for activity on your account.</p>
              <h3 className="font-black text-white">2. Safe and Respectful Conduct</h3>
              <p>No harassment, threats, hate speech, stalking, sexual exploitation, trafficking, impersonation, scams, intimate image sharing without consent, unsolicited sexual content, spam, or solicitation. No minors may appear in profiles or photos. Do not contact people after they block or withdraw consent.</p>
              <h3 className="font-black text-white">3. Dating, Compatibility, and Verification</h3>
              <p>Pops and matches are not guarantees of compatibility, safety, conduct, or availability. AI-generated prompts assist conversation and are not professional advice. Verification is a review status, not a background check or guarantee of identity.</p>
              <h3 className="font-black text-white">4. User Content and License</h3>
              <p>You retain ownership of content you submit. You grant FLOAT a non-exclusive, limited license to host, process, display, and distribute that content to operate and improve the service. You represent that you own it or have all necessary permissions. We may remove content that violates these terms or applicable law.</p>
              <h3 className="font-black text-white">5. Privacy and Data</h3>
              <p>We process account, profile, location, usage, device, and security data for matching and service operation. Photos and profile details may be visible to users or moderation systems according to app controls. Do not share sensitive secrets in profile or chat fields. Location is used only as configured and may be approximate. Request deletion or access through the in-app support channel.</p>
              <h3 className="font-black text-white">6. Payments, Purchases, and Refunds</h3>
              <p>Paid perks and subscriptions are optional and governed by the applicable store or payment provider. Purchases are not transferable. Digital perks may not be refundable where local law does not require it. Notify support promptly about unauthorized charges.</p>
              <h3 className="font-black text-white">7. Reporting, Moderation, and Enforcement</h3>
              <p>Use in-app reporting and blocking tools. We may preserve evidence, review reports, restrict features, remove content, or terminate accounts to protect users or comply with law. Appeals do not guarantee reinstatement.</p>
              <h3 className="font-black text-white">8. Safety and Emergency Disclaimer</h3>
              <p>Meet in public, tell a trusted person, arrange your own transportation, and trust your judgment. FLOAT cannot verify every participant or predict criminal conduct. Contact local emergency services if you are in immediate danger.</p>
              <h3 className="font-black text-white">9. Disclaimers and Limitation of Liability</h3>
              <p>FLOAT is provided “as is” and “as available” to the maximum extent permitted by law. We disclaim implied warranties and are not liable for indirect, incidental, or consequential losses. Nothing in these terms excludes liability that cannot legally be excluded.</p>
              <h3 className="font-black text-white">10. Termination and Changes</h3>
              <p>You may stop using FLOAT or close your account at any time. We may modify these terms with notice where required. Continued use after an effective change means acceptance. For legal or privacy questions, contact FLOAT support through the app’s support channel.</p>
            </div>
            <div className="border-t border-white/10 p-4">
              <button type="button" onClick={() => { setAcceptedTerms(true); setShowTerms(false); }} className="w-full rounded-2xl bg-amber-400 px-5 py-3 text-sm font-black text-[#07090F]">
                I Agree
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}

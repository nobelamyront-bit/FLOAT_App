import { useEffect, useMemo, useRef, useState, type FormEvent } from 'react';
import { Clock, Flag, Lock, MessageCircle, Send, Sparkles, Unlock, X } from 'lucide-react';
import { LAST_LOOK_ICEBREAKERS, UNLOCK_QUIZ_QUESTIONS } from '../../constants/options';
import { CompatibilityAIService } from '../../services/compatibilityAIService';
import { DataService } from '../../services/dataService';
import { SoundService } from '../../services/soundService';
import { SupabaseService } from '../../services/supabaseService';
import type {
  BackendMode,
  ChatMessage,
  MatchRecord,
  MonetizationSummary,
  PartnerSimulationMode,
  Profile,
} from '../../types';
import { formatDurationMs, getFallbackAvatar } from '../../utils/format';
import { CARD_SURFACE_STYLE } from '../../utils/styles';

interface MatchesAndChatScreenProps {
  currentUser: Profile;
  backendMode: BackendMode;
  monetization: MonetizationSummary;
  selectedMatchId: string | null;
  onSelectMatchId: (matchId: string) => void;
  onProfileMutated: () => void;
  onToast: (msg: string) => void;
}

export function MatchesAndChatScreen({
  currentUser,
  backendMode,
  monetization,
  selectedMatchId,
  onSelectMatchId,
  onProfileMutated,
  onToast,
}: MatchesAndChatScreenProps) {
  const [tick, setTick] = useState(0);
  const [nowMs, setNowMs] = useState(() => Date.now());
  const [matches, setMatches] = useState<MatchRecord[]>([]);
  const [profilesMap, setProfilesMap] = useState<Record<string, Profile>>({});
  const [messages, setMessages] = useState<ChatMessage[]>([]);
  const [draftMsg, setDraftMsg] = useState('');
  const [quizAnswers, setQuizAnswers] = useState<Record<string, string>>({});
  const [aiTestAnswers, setAiTestAnswers] = useState<Record<number, number>>({});
  const [partnerSimMode, setPartnerSimMode] = useState<PartnerSimulationMode>('auto');
  const [isGeneratingAI, setIsGeneratingAI] = useState(false);
  const [showLastLookModal, setShowLastLookModal] = useState(false);
  const [selectedLastLookPrompt, setSelectedLastLookPrompt] = useState(LAST_LOOK_ICEBREAKERS[0]);
  const messagesEndRef = useRef<HTMLDivElement | null>(null);

  useEffect(() => {
    const interval = setInterval(() => setNowMs(Date.now()), 1000);
    return () => clearInterval(interval);
  }, []);

  useEffect(() => {
    let cancelled = false;
    async function loadMatches() {
      if (backendMode === 'sandbox') {
        if (cancelled) return;
        setMatches(DataService.getMatchesForUser(currentUser.id));
        setProfilesMap(DataService.getProfilesMap());
        return;
      }
      try {
        const list = await SupabaseService.getMatchesForUser(currentUser.id);
        const partnerIds = list.map((m) =>
          m.user1_id === currentUser.id ? m.user2_id : m.user1_id
        );
        const map = await SupabaseService.getProfilesMap(partnerIds);
        if (cancelled) return;
        setMatches(list);
        setProfilesMap(map);
      } catch (err) {
        if (!cancelled) onToast((err as Error).message || 'Failed to load matches');
      }
    }
    loadMatches();
    return () => {
      cancelled = true;
    };
  }, [currentUser.id, backendMode, tick, onToast]);

  const activeMatch = useMemo(() => {
    if (!matches.length) return null;
    return matches.find((m) => m.id === selectedMatchId) || matches[0];
  }, [matches, selectedMatchId]);

  const partnerId = activeMatch
    ? activeMatch.user1_id === currentUser.id
      ? activeMatch.user2_id
      : activeMatch.user1_id
    : null;
  const partner = partnerId ? profilesMap[partnerId] || null : null;

  useEffect(() => {
    if (!activeMatch || !partner) return;
    const status = activeMatch.compatibility_status || 'passed';
    if (
      status === 'pending_ai_test' &&
      (!activeMatch.ai_questions || activeMatch.ai_questions.length < 3) &&
      !isGeneratingAI
    ) {
      let cancelled = false;
      setIsGeneratingAI(true);
      const genPromise =
        backendMode === 'cloud'
          ? SupabaseService.generateMatchAIQuestions(activeMatch.id)
          : CompatibilityAIService.generateThreeScenarioQuestions(currentUser, partner).then(
              (qs) => {
                DataService.setMatchAIQuestions(activeMatch.id, qs);
                return qs;
              }
            );

      genPromise
        .then(() => {
          if (!cancelled) {
            setIsGeneratingAI(false);
            setTick((t) => t + 1);
          }
        })
        .catch(() => {
          if (!cancelled) setIsGeneratingAI(false);
        });

      return () => {
        cancelled = true;
      };
    }
  }, [
    activeMatch?.id,
    activeMatch?.compatibility_status,
    activeMatch?.ai_questions?.length,
    partner?.id,
    backendMode,
    currentUser,
    isGeneratingAI,
    partner,
  ]);

  useEffect(() => {
    setAiTestAnswers({});
  }, [activeMatch?.id]);

  useEffect(() => {
    if (!activeMatch) {
      setMessages([]);
      return;
    }
    if (backendMode === 'sandbox') {
      setMessages(DataService.getMessages(activeMatch.id));
      return;
    }

    let cancelled = false;
    SupabaseService.getMessages(activeMatch.id)
      .then((msgs) => {
        if (!cancelled) setMessages(msgs);
      })
      .catch(() => {});

    const unsubscribe = SupabaseService.subscribeToMatchMessages(activeMatch.id, (newMsg) => {
      setMessages((prev) => (prev.some((m) => m.id === newMsg.id) ? prev : [...prev, newMsg]));
    });

    return () => {
      cancelled = true;
      unsubscribe();
    };
  }, [activeMatch?.id, backendMode, tick]);

  useEffect(() => {
    messagesEndRef.current?.scrollIntoView({ behavior: 'smooth' });
  }, [messages.length, activeMatch?.id]);

  if (matches.length === 0 || !activeMatch) {
    return (
      <div className="max-w-xl mx-auto px-4 pt-8">
        <div
          className="rounded-[1.75rem] p-8 border border-white/[0.12] shadow-[0_20px_50px_rgba(0,0,0,0.65)] text-center space-y-3"
          style={CARD_SURFACE_STYLE}
        >
          <div className="w-14 h-14 rounded-2xl bg-white/[0.06] border border-white/10 text-amber-300 flex items-center justify-center mx-auto">
            <MessageCircle className="w-7 h-7" />
          </div>
          <h2 className="text-2xl font-black tracking-tight text-white">No Mutual Floats Yet</h2>
          <p className="text-sm text-slate-300/90 max-w-md mx-auto leading-relaxed">
            Leave balloons floating during the day, then jump to the 8:00 PM Reckoning to accept mutual floats and take the 3-Question AI Compatibility Check.
          </p>
        </div>
      </div>
    );
  }

  const compatibilityStatus = activeMatch.compatibility_status || 'passed';
  const remainingMs = Math.max(0, new Date(activeMatch.chat_expires_at).getTime() - nowMs);
  const isLocked = activeMatch.is_locked || remainingMs <= 0;
  const hasUsedLastLook = monetization.lastLookMatchIds?.includes(activeMatch.id);
  const myAlreadySubmitted = Boolean(activeMatch.answers_by_user?.[currentUser.id]);

  const handleSend = async (e: FormEvent) => {
    e.preventDefault();
    if (isLocked || compatibilityStatus !== 'passed' || !draftMsg.trim()) return;
    const text = draftMsg;
    setDraftMsg('');

    if (backendMode === 'sandbox') {
      DataService.sendMessage(activeMatch.id, currentUser.id, text);
      setTick((t) => t + 1);
      return;
    }

    try {
      const sent = await SupabaseService.sendMessage(activeMatch.id, currentUser.id, text);
      setMessages((prev) => (prev.some((m) => m.id === sent.id) ? prev : [...prev, sent]));
    } catch (err) {
      setDraftMsg(text);
      onToast((err as Error).message || 'Failed to send message');
    }
  };

  const handleSimulateExpiry = () => {
    DataService.expireMatchChat(activeMatch.id);
    setQuizAnswers({});
    setTick((t) => t + 1);
  };

  const handleLastLookPurchase = async () => {
    if (backendMode === 'sandbox') {
      DataService.simulatePurchaseLastLook(currentUser.id, activeMatch.id, selectedLastLookPrompt);
      setShowLastLookModal(false);
      setTick((t) => t + 1);
      onProfileMutated();
      onToast('Simulated $0.99 Last Look purchase — anonymous icebreaker sent!');
      return;
    }

    try {
      const url = await SupabaseService.createCheckoutSession({
        productKey: 'last_look',
        matchId: activeMatch.id,
        icebreakerText: selectedLastLookPrompt,
      });
      window.location.href = url;
    } catch (err) {
      onToast((err as Error).message || 'Unable to start Paystack checkout');
    }
  };

  const handleSubmitAITest = async (e: FormEvent) => {
    e.preventDefault();
    const qs = activeMatch.ai_questions || [];
    if (qs.length < 3) return;
    const answersArr = [0, 1, 2].map((i) => aiTestAnswers[i]);
    if (answersArr.some((v) => typeof v !== 'number')) return;

    if (backendMode === 'sandbox') {
      const updated = DataService.submitCompatibilityAnswers(
        activeMatch.id,
        currentUser.id,
        answersArr,
        partnerSimMode
      );
      setTick((t) => t + 1);
      if (updated?.compatibility_status === 'passed') {
        SoundService.playFloat();
        onToast(`🎉 Compatibility Passed (${updated.compatibility_score}/3)! Chat unlocked.`);
      } else if (updated?.compatibility_status === 'failed') {
        SoundService.playPop();
        onToast(`💥 Compatibility Failed (${updated.compatibility_score}/3). Not a match.`);
      }
      return;
    }

    try {
      const updated = await SupabaseService.submitCompatibilityAnswers(activeMatch.id, answersArr);
      setTick((t) => t + 1);
      if (updated.compatibility_status === 'passed') {
        SoundService.playFloat();
        onToast(`🎉 Compatibility Passed (${updated.compatibility_score}/3)! Chat unlocked.`);
      } else if (updated.compatibility_status === 'failed') {
        SoundService.playPop();
        onToast(`💥 Compatibility Failed (${updated.compatibility_score}/3). Not a match.`);
      } else {
        onToast('Answers saved! Waiting for your match to complete their 3 scenarios.');
      }
    } catch (err) {
      onToast((err as Error).message || 'Failed to submit compatibility answers');
    }
  };

  const handleRegenerateAITest = async () => {
    if (!partner) return;
    setIsGeneratingAI(true);
    try {
      if (backendMode === 'cloud') {
        await SupabaseService.generateMatchAIQuestions(activeMatch.id, true);
      } else {
        const freshQs = await CompatibilityAIService.generateThreeScenarioQuestions(
          currentUser,
          partner
        );
        DataService.retryCompatibilityTest(activeMatch.id, freshQs);
      }
      setAiTestAnswers({});
      setTick((t) => t + 1);
    } finally {
      setIsGeneratingAI(false);
    }
  };

  const allQuizAnswered = UNLOCK_QUIZ_QUESTIONS.every((q) => Boolean(quizAnswers[q.id]));

  const handleUnlockWithQuiz = async (e: FormEvent) => {
    e.preventDefault();
    if (!allQuizAnswered) return;
    const summary = Object.values(quizAnswers).join(' • ');
    if (backendMode === 'sandbox') {
      DataService.unlockMatchChat(activeMatch.id);
      DataService.sendMessage(
        activeMatch.id,
        currentUser.id,
        `🔓 Unlocked our chat via the 3-Question Compatibility Quiz! (${summary})`
      );
      setQuizAnswers({});
      setTick((t) => t + 1);
      return;
    }

    try {
      await SupabaseService.unlockMatchChat(activeMatch.id, summary);
      setQuizAnswers({});
      setTick((t) => t + 1);
    } catch (err) {
      onToast((err as Error).message || 'Failed to unlock match chat');
    }
  };

  const handleReportBlockPartner = async () => {
    if (!partnerId) return;
    if (backendMode === 'cloud') {
      try {
        await SupabaseService.reportAndBlockUser(partnerId, 'Reported from match chat', true);
        onToast('User reported and blocked.');
        setTick((t) => t + 1);
      } catch (err) {
        onToast((err as Error).message || 'Failed to report user');
      }
    } else {
      onToast('Report & block is active in live Supabase mode.');
    }
  };

  return (
    <div className="max-w-3xl mx-auto px-4 pt-5">
      <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
        <div
          className="rounded-[1.75rem] p-4 border border-white/[0.12] shadow-[0_20px_50px_rgba(0,0,0,0.65)] space-y-2.5 h-fit"
          style={CARD_SURFACE_STYLE}
        >
          <div className="px-2 py-1 text-[11px] font-extrabold uppercase tracking-[0.18em] text-amber-300/80">
            Mutual Floats ({matches.length})
          </div>
          {matches.map((m) => {
            const pId = m.user1_id === currentUser.id ? m.user2_id : m.user1_id;
            const p = profilesMap[pId];
            const selected = m.id === activeMatch.id;
            const mStatus = m.compatibility_status || 'passed';
            const mExpired = m.is_locked || new Date(m.chat_expires_at).getTime() <= nowMs;

            return (
              <button
                key={m.id}
                type="button"
                onClick={() => onSelectMatchId(m.id)}
                className={`w-full text-left p-3 rounded-2xl border transition flex items-center gap-3 ${
                  selected
                    ? 'bg-amber-400/15 text-white border-amber-400/50 shadow-[0_0_20px_rgba(251,191,36,0.12)]'
                    : 'bg-white/[0.04] hover:bg-white/[0.08] text-slate-200 border-white/[0.08]'
                }`}
              >
                <img
                  src={p?.avatar_url}
                  alt={p?.display_name}
                  onError={(e) => {
                    e.currentTarget.src = getFallbackAvatar(p?.display_name || 'FLOAT', '200x200');
                  }}
                  className="w-11 h-11 rounded-full object-cover object-top shrink-0 bg-slate-800 border border-white/10"
                />
                <div className="min-w-0 flex-1">
                  <div className="flex items-center gap-1.5">
                    <span className="font-bold text-sm truncate">{p?.display_name}</span>
                    {m.is_fate_match && (
                      <span className="text-[9px] font-black uppercase px-1.5 py-0.5 rounded bg-amber-400 text-[#07090F]">
                        Fate
                      </span>
                    )}
                  </div>
                  <div
                    className={`text-[11px] font-semibold flex items-center gap-1 ${
                      mStatus === 'failed'
                        ? 'text-[#FF7A63]'
                        : mStatus === 'pending_ai_test'
                        ? 'text-amber-300'
                        : mExpired
                        ? 'text-[#FF7A63]'
                        : selected
                        ? 'text-emerald-300'
                        : 'text-slate-400'
                    }`}
                  >
                    {mStatus === 'pending_ai_test' ? (
                      <>
                        <Sparkles className="w-3 h-3" />
                        <span>AI Test Required</span>
                      </>
                    ) : mStatus === 'failed' ? (
                      <>
                        <X className="w-3 h-3" />
                        <span>Incompatible ({m.compatibility_score ?? 0}/3)</span>
                      </>
                    ) : mExpired ? (
                      <>
                        <Lock className="w-3 h-3" />
                        <span>Locked • Quiz Needed</span>
                      </>
                    ) : (
                      <>
                        <Clock className="w-3 h-3" />
                        <span>Chat Open ({m.compatibility_score ?? 3}/3)</span>
                      </>
                    )}
                  </div>
                </div>
              </button>
            );
          })}
        </div>

        <div
          className="md:col-span-2 rounded-[1.75rem] border border-white/[0.12] shadow-[0_20px_50px_rgba(0,0,0,0.65)] flex flex-col overflow-hidden min-h-[500px]"
          style={CARD_SURFACE_STYLE}
        >
          <div className="px-5 py-4 bg-white/[0.03] border-b border-white/[0.08] flex flex-wrap items-center justify-between gap-3">
            <div className="flex items-center gap-3">
              <img
                src={partner?.avatar_url}
                alt={partner?.display_name}
                onError={(e) => {
                  e.currentTarget.src = getFallbackAvatar(
                    partner?.display_name || 'FLOAT',
                    '200x200'
                  );
                }}
                className="w-10 h-10 rounded-full object-cover object-top bg-slate-800 border border-white/15"
              />
              <div>
                <div className="flex items-center gap-2">
                  <h3 className="font-extrabold text-base leading-tight text-white">
                    {partner?.display_name}, {partner?.age}
                  </h3>
                  {activeMatch.is_fate_match && (
                    <span className="text-[10px] font-black uppercase tracking-wider px-2 py-0.5 rounded-full bg-amber-400 text-[#07090F]">
                      ✨ Fate Match
                    </span>
                  )}
                </div>
                <p className="text-xs text-slate-400">{partner?.city}</p>
              </div>
            </div>

            <div className="flex flex-wrap items-center gap-2">
              {compatibilityStatus === 'passed' && (
                <>
                  <div
                    className={`px-3 py-1.5 rounded-full font-mono text-xs font-bold flex items-center gap-1.5 ${
                      isLocked
                        ? 'bg-[#FF4D2D]/20 text-[#FF7A63] border border-[#FF4D2D]/40'
                        : 'bg-white/[0.07] text-amber-200 border border-white/10'
                    }`}
                  >
                    {isLocked ? (
                      <Lock className="w-3.5 h-3.5 text-[#FF4D2D]" />
                    ) : (
                      <Clock className="w-3.5 h-3.5 text-[#FF4D2D]" />
                    )}
                    <span>{isLocked ? 'WINDOW EXPIRED' : formatDurationMs(remainingMs)}</span>
                  </div>

                  {!isLocked && !hasUsedLastLook && (
                    <button
                      type="button"
                      onClick={() => setShowLastLookModal(true)}
                      className="text-[11px] font-bold px-2.5 py-1.5 rounded-xl bg-amber-400/15 hover:bg-amber-400/25 text-amber-300 border border-amber-400/30 transition"
                    >
                      {backendMode === 'cloud' ? 'Last Look (R19)' : 'Last Look ($0.99)'}
                    </button>
                  )}

                  {backendMode === 'sandbox' && !isLocked && (
                    <button
                      type="button"
                      onClick={handleSimulateExpiry}
                      className="text-[11px] font-bold px-2.5 py-1.5 rounded-xl bg-white/[0.06] hover:bg-white/[0.12] text-slate-300 border border-white/10 transition"
                    >
                      Simulate 72h Expiry
                    </button>
                  )}
                </>
              )}
              <button
                type="button"
                onClick={handleReportBlockPartner}
                title="Report & Block User"
                className="p-2 rounded-xl bg-white/[0.05] hover:bg-rose-950/60 border border-white/10 text-slate-400 hover:text-rose-300 transition"
              >
                <Flag className="w-3.5 h-3.5" />
              </button>
            </div>
          </div>

          {compatibilityStatus === 'pending_ai_test' && (
            <div className="p-5 sm:p-6 space-y-5 flex-1 overflow-y-auto">
              <div className="p-4 rounded-2xl bg-amber-400/10 border border-amber-400/30 space-y-1.5">
                <div className="flex items-center justify-between gap-2">
                  <div className="flex items-center gap-2 text-xs font-black uppercase tracking-wider text-amber-300">
                    <Sparkles className="w-4 h-4" />
                    <span>AI Compatibility Gate • 3 Dating Scenarios</span>
                  </div>
                  <span className="text-[11px] font-bold px-2 py-0.5 rounded-full bg-white/10 text-amber-200">
                    Pass: 2/3 Match
                  </span>
                </div>
                <p className="text-xs text-slate-300 leading-relaxed">
                  Before chat unlocks, FLOAT’s AI asks both you and{' '}
                  <strong className="text-white">{partner?.display_name}</strong> the exact same 3 couple & dating scenarios. Match at least <strong className="text-emerald-300">2 of 3</strong> responses to unlock chat!
                </p>
              </div>

              {backendMode === 'cloud' && myAlreadySubmitted ? (
                <div className="py-10 text-center space-y-2">
                  <p className="text-sm font-bold text-amber-300">Answers Submitted!</p>
                  <p className="text-xs text-slate-400">
                    Waiting for {partner?.display_name} to finish their 3 scenarios.
                  </p>
                </div>
              ) : isGeneratingAI || !activeMatch.ai_questions || activeMatch.ai_questions.length < 3 ? (
                <div className="py-12 text-center space-y-3">
                  <div className="w-10 h-10 rounded-full border-2 border-amber-400 border-t-transparent animate-spin mx-auto" />
                  <p className="text-xs font-bold uppercase tracking-widest text-amber-300">
                    AI Generating 3 Couple Scenarios...
                  </p>
                </div>
              ) : (
                <form onSubmit={handleSubmitAITest} className="space-y-5">
                  {activeMatch.ai_questions.map((q, qIdx) => (
                    <div key={q.id} className="space-y-2">
                      <div className="text-xs font-extrabold text-amber-200">
                        Scenario {qIdx + 1}:{' '}
                        <span className="text-white font-semibold">{q.scenario}</span>
                      </div>
                      <div className="grid grid-cols-1 gap-2">
                        {q.options.map((opt, optIdx) => {
                          const chosen = aiTestAnswers[qIdx] === optIdx;
                          return (
                            <button
                              key={optIdx}
                              type="button"
                              onClick={() =>
                                setAiTestAnswers((prev) => ({ ...prev, [qIdx]: optIdx }))
                              }
                              className={`text-left px-4 py-2.5 rounded-xl border text-xs transition ${
                                chosen
                                  ? 'bg-amber-400 text-[#07090F] font-bold border-amber-300'
                                  : 'bg-white/[0.04] hover:bg-white/[0.08] text-slate-200 border-white/10'
                              }`}
                            >
                              {opt}
                            </button>
                          );
                        })}
                      </div>
                    </div>
                  ))}

                  {backendMode === 'sandbox' && (
                    <div className="p-3 rounded-xl bg-white/[0.03] border border-white/10 flex flex-wrap items-center justify-between gap-2">
                      <span className="text-[11px] font-semibold text-slate-400">
                        Sandbox Partner Answer Mode:
                      </span>
                      <div className="flex gap-1.5">
                        {(
                          [
                            { id: 'auto', label: 'Realistic AI' },
                            { id: 'pass', label: 'Force Pass (3/3)' },
                            { id: 'fail', label: 'Force Fail (0/3)' },
                          ] as const
                        ).map((mode) => (
                          <button
                            key={mode.id}
                            type="button"
                            onClick={() => setPartnerSimMode(mode.id)}
                            className={`px-2.5 py-1 rounded-lg text-[10px] font-bold uppercase tracking-wider border transition ${
                              partnerSimMode === mode.id
                                ? 'bg-white/15 text-amber-300 border-amber-400/40'
                                : 'bg-transparent text-slate-400 border-white/10'
                            }`}
                          >
                            {mode.label}
                          </button>
                        ))}
                      </div>
                    </div>
                  )}

                  <button
                    type="submit"
                    disabled={[0, 1, 2].some((i) => typeof aiTestAnswers[i] !== 'number')}
                    className="w-full py-3.5 rounded-2xl bg-gradient-to-r from-[#FF4D2D] to-orange-500 disabled:from-slate-800 disabled:to-slate-800 disabled:text-slate-500 text-white font-black text-xs uppercase tracking-widest transition"
                  >
                    Submit Answers & Grade Compatibility
                  </button>
                </form>
              )}
            </div>
          )}

          {compatibilityStatus === 'failed' && (
            <div className="p-6 sm:p-8 flex-1 flex flex-col justify-center space-y-5 text-center">
              <div className="w-16 h-16 rounded-full bg-[#FF4D2D]/15 border border-[#FF4D2D]/40 text-[#FF4D2D] flex items-center justify-center mx-auto text-2xl">
                💥
              </div>
              <div className="space-y-1.5">
                <div className="text-[11px] font-black uppercase tracking-[0.22em] text-[#FF7A63]">
                  Matching Failed • {activeMatch.compatibility_score ?? 0} / 3 Aligned
                </div>
                <h3 className="text-2xl font-black text-white">Not Compatible</h3>
                <p className="text-xs sm:text-sm text-slate-300 max-w-md mx-auto leading-relaxed">
                  You and <strong className="text-white">{partner?.display_name}</strong> only matched on{' '}
                  <strong className="text-[#FF7A63]">{activeMatch.compatibility_score ?? 0} of 3</strong> AI relationship scenarios. Chat remains sealed so you only invest energy in real alignment.
                </p>
              </div>

              {Array.isArray(activeMatch.ai_questions) && activeMatch.ai_questions.length === 3 && (
                <div className="text-left space-y-2.5 bg-white/[0.03] border border-white/10 rounded-2xl p-4">
                  {activeMatch.ai_questions.map((q, i) => {
                    const myIdx = activeMatch.answers_by_user?.[currentUser.id]?.[i];
                    const theirIdx = partnerId
                      ? activeMatch.answers_by_user?.[partnerId]?.[i]
                      : undefined;
                    const matched = myIdx === theirIdx;
                    return (
                      <div
                        key={q.id}
                        className="text-xs border-b last:border-b-0 border-white/[0.07] pb-2 last:pb-0"
                      >
                        <div className="flex items-center justify-between font-bold text-slate-200">
                          <span>
                            Q{i + 1}: {q.scenario}
                          </span>
                          <span className={matched ? 'text-emerald-400' : 'text-[#FF7A63]'}>
                            {matched ? '✓ Match' : '✕ Mismatch'}
                          </span>
                        </div>
                        <div className="text-[11px] text-slate-400 mt-1">
                          You:{' '}
                          <span className="text-slate-200">
                            {typeof myIdx === 'number' ? q.options[myIdx] : '—'}
                          </span>{' '}
                          • {partner?.display_name}:{' '}
                          <span className="text-slate-200">
                            {typeof theirIdx === 'number' ? q.options[theirIdx] : '—'}
                          </span>
                        </div>
                      </div>
                    );
                  })}
                </div>
              )}

              {backendMode === 'sandbox' && (
                <div>
                  <button
                    type="button"
                    onClick={handleRegenerateAITest}
                    className="px-4 py-2.5 rounded-xl bg-white/[0.07] hover:bg-white/[0.12] border border-white/15 text-xs font-bold text-amber-200 transition"
                  >
                    Sandbox: Retry with 3 New AI Scenarios
                  </button>
                </div>
              )}
            </div>
          )}

          {compatibilityStatus === 'passed' && (
            <>
              {showLastLookModal && (
                <div className="p-5 bg-amber-400/10 border-b border-amber-400/20 space-y-3">
                  <div className="flex items-center justify-between">
                    <div className="text-xs font-black uppercase tracking-wider text-amber-300">
                      Last Look ({backendMode === 'cloud' ? 'R19' : '$0.99'}) — Send One Pre-Written Icebreaker Before Expiry
                    </div>
                    <button
                      type="button"
                      onClick={() => setShowLastLookModal(false)}
                      className="text-xs font-bold text-slate-400 hover:text-white"
                    >
                      Close
                    </button>
                  </div>
                  <div className="space-y-2">
                    {LAST_LOOK_ICEBREAKERS.map((prompt) => (
                      <button
                        key={prompt}
                        type="button"
                        onClick={() => setSelectedLastLookPrompt(prompt)}
                        className={`w-full text-left text-xs p-3 rounded-xl border transition ${
                          selectedLastLookPrompt === prompt
                            ? 'bg-amber-400 text-[#07090F] font-bold border-amber-300'
                            : 'bg-white/[0.05] text-slate-200 border-white/10 hover:bg-white/[0.09]'
                        }`}
                      >
                        “{prompt}”
                      </button>
                    ))}
                  </div>
                  <button
                    type="button"
                    onClick={handleLastLookPurchase}
                    className="w-full py-2.5 rounded-xl bg-gradient-to-r from-[#FF4D2D] to-orange-500 text-white text-xs font-black uppercase tracking-wider transition"
                  >
                    {backendMode === 'cloud'
                      ? 'Pay R19 via Paystack & Send Icebreaker'
                      : 'Simulate Purchase ($0.99) & Send Icebreaker'}
                  </button>
                </div>
              )}

              {isLocked ? (
                <form
                  onSubmit={handleUnlockWithQuiz}
                  className="p-6 space-y-5 flex-1 overflow-y-auto"
                >
                  <div className="bg-[#FF4D2D]/10 border border-[#FF4D2D]/30 rounded-2xl p-4 flex items-start gap-3">
                    <Lock className="w-5 h-5 text-[#FF4D2D] shrink-0 mt-0.5" />
                    <div>
                      <h4 className="font-extrabold text-sm text-white">
                        72-Hour Chat Window Expired
                      </h4>
                      <p className="text-xs text-slate-300 mt-0.5">
                        Complete this 3-question compatibility quiz to unlock your chat with{' '}
                        <strong className="text-amber-300">{partner?.display_name}</strong> for another 72 hours.
                      </p>
                    </div>
                  </div>

                  <div className="space-y-4">
                    {UNLOCK_QUIZ_QUESTIONS.map((q, idx) => (
                      <div key={q.id} className="space-y-2">
                        <div className="text-xs font-extrabold text-slate-200">
                          {idx + 1}. {q.question}
                        </div>
                        <div className="grid grid-cols-1 gap-2">
                          {q.options.map((opt) => {
                            const chosen = quizAnswers[q.id] === opt;
                            return (
                              <button
                                key={opt}
                                type="button"
                                onClick={() =>
                                  setQuizAnswers((prev) => ({ ...prev, [q.id]: opt }))
                                }
                                className={`text-left px-4 py-2.5 rounded-xl border text-xs font-semibold transition ${
                                  chosen
                                    ? 'bg-amber-400 text-[#07090F] font-bold border-amber-300'
                                    : 'bg-white/[0.04] hover:bg-white/[0.08] text-slate-200 border-white/10'
                                }`}
                              >
                                {opt}
                              </button>
                            );
                          })}
                        </div>
                      </div>
                    ))}
                  </div>

                  <button
                    type="submit"
                    disabled={!allQuizAnswered}
                    className="w-full py-3.5 rounded-2xl bg-gradient-to-r from-[#FF4D2D] to-orange-500 disabled:from-slate-700 disabled:to-slate-800 disabled:text-slate-400 text-white font-black text-xs uppercase tracking-widest transition flex items-center justify-center gap-2"
                  >
                    <Unlock className="w-4 h-4" />
                    <span>Unlock Match Chat (+72h)</span>
                  </button>
                </form>
              ) : (
                <>
                  <div className="flex-1 p-5 space-y-3 overflow-y-auto max-h-[360px]">
                    {messages.map((msg) => {
                      const isMine = msg.sender_id === currentUser.id;
                      return (
                        <div
                          key={msg.id}
                          className={`flex ${isMine ? 'justify-end' : 'justify-start'}`}
                        >
                          <div
                            className={`max-w-[80%] rounded-2xl px-4 py-2.5 text-sm leading-relaxed ${
                              isMine
                                ? 'bg-gradient-to-r from-amber-400 to-amber-500 text-[#07090F] font-medium rounded-br-sm shadow-[0_0_20px_rgba(251,191,36,0.18)]'
                                : 'bg-white/[0.07] text-slate-100 border border-white/10 rounded-bl-sm'
                            }`}
                          >
                            {msg.content}
                          </div>
                        </div>
                      );
                    })}
                    <div ref={messagesEndRef} />
                  </div>

                  <form
                    onSubmit={handleSend}
                    className="p-3.5 bg-white/[0.03] border-t border-white/[0.08] flex items-center gap-2"
                  >
                    <input
                      type="text"
                      value={draftMsg}
                      onChange={(e) => setDraftMsg(e.target.value)}
                      placeholder={`Message ${partner?.display_name}...`}
                      className="flex-1 rounded-2xl border border-white/15 bg-[#090D16] text-white placeholder-slate-500 px-4 py-3 text-sm focus:outline-none focus:border-amber-400/60"
                    />
                    <button
                      type="submit"
                      disabled={!draftMsg.trim()}
                      className="p-3.5 rounded-2xl bg-[#FF4D2D] hover:bg-[#E63E20] disabled:bg-slate-800 disabled:text-slate-500 text-white transition"
                      title="Send Message"
                    >
                      <Send className="w-4 h-4" />
                    </button>
                  </form>
                </>
              )}
            </>
          )}
        </div>
      </div>
    </div>
  );
}

import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { Bell, Compass, Heart, MessageCircle, User } from 'lucide-react';
import { LoginScreen } from './components/auth/LoginScreen';
import { ProfileSetupScreen } from './components/auth/ProfileSetupScreen';
import { MatchesAndChatScreen } from './components/chat/MatchesAndChatScreen';
import { DevPanel } from './components/common/DevPanel';
import { ErrorBoundary } from './components/common/ErrorBoundary';
import { FloatBrandLogo } from './components/common/FloatBrandLogo';
import { SplashScreen } from './components/common/SplashScreen';
import { TodayPopScreen } from './components/discover/TodayPopScreen';
import { ProfileScreen } from './components/profile/ProfileScreen';
import { AppSettingsScreen } from './components/profile/AppSettingsScreen';
import { ReckoningScreen } from './components/reckoning/ReckoningScreen';
import { PerksAndStoreScreen } from './components/store/PerksAndStoreScreen';
import { isSandboxEnabled, supabase } from './lib/supabase';
import { AuthService } from './services/authService';
import { DataService } from './services/dataService';
import { SchedulerService } from './services/schedulerService';
import { SupabaseService } from './services/supabaseService';
import type {
  AppTab,
  BackendMode,
  MonetizationSummary,
  Profile,
  SimTriggerAction,
} from './types';
import { APP_BACKGROUND_STYLE } from './utils/styles';

const DEFAULT_MONETIZATION: MonetizationSummary = {
  isFloatPlus: false,
  subscription: null,
  bubbles: 3,
  rewindsUsedOnDay: {},
  superFloatedOnDay: {},
  wildcardPassOnDay: {},
  isGhostActive: false,
  ghostExpiresAt: null,
  isPopShieldActive: false,
  popShieldExpiresAt: null,
  lastLookMatchIds: [],
};

function getCalendarDayNumber(): number {
  return Math.max(1, Math.floor(Date.now() / (24 * 3600 * 1000)));
}

function AppShellContent() {
  const [showSplash, setShowSplash] = useState(true);
  const [backendMode, setBackendMode] = useState<BackendMode>(() =>
    AuthService.getCurrentUser() && isSandboxEnabled ? 'sandbox' : 'cloud'
  );
  const [currentUser, setCurrentUser] = useState<Profile | null>(() =>
    isSandboxEnabled ? AuthService.getCurrentUser() : null
  );
  const [pendingUser, setPendingUser] = useState<Profile | null>(null);
  const [isEditingProfile, setIsEditingProfile] = useState(false);
  const [isViewingSettings, setIsViewingSettings] = useState(false);
  const [activeTab, setActiveTab] = useState<AppTab>('discover');
  const [selectedMatchId, setSelectedMatchId] = useState<string | null>(null);
  const [simState, setSimState] = useState(() => DataService.getSimState());
  const [cloudMonetization, setCloudMonetization] =
    useState<MonetizationSummary>(DEFAULT_MONETIZATION);
  const [cloudReckoningCount, setCloudReckoningCount] = useState(0);
  const [cloudMatchCount, setCloudMatchCount] = useState(0);
  const [toast, setToast] = useState<string | null>(null);
  const [storeTick, setStoreTick] = useState(0);
  const toastTimerRef = useRef<ReturnType<typeof setTimeout> | null>(null);

  useEffect(() => {
    return () => {
      if (toastTimerRef.current) clearTimeout(toastTimerRef.current);
    };
  }, []);

  const showToast = useCallback((msg: string) => {
    setToast(msg);
    if (toastTimerRef.current) clearTimeout(toastTimerRef.current);
    toastTimerRef.current = setTimeout(() => setToast(null), 3200);
  }, []);

  const syncCloudSession = useCallback(async () => {
    if (!supabase) return;
    const session = await SupabaseService.getSession();
    if (!session?.user) {
      if (!isSandboxEnabled || !AuthService.getCurrentUser()) {
        setCurrentUser(null);
      }
      return;
    }

    setBackendMode('cloud');
    const authUser = session.user;
    const existingProfile = await SupabaseService.getProfileById(authUser.id);
    if (!existingProfile) {
      setPendingUser({
        id: authUser.id,
        display_name: authUser.email?.split('@')[0] || 'New Member',
        age: 27,
        gender: 'Woman',
        sexuality: 'Straight',
        city: 'Brooklyn, NY',
        lat: 40.6782,
        lng: -73.9442,
        bio: '',
        icebreaker_1: '',
        icebreaker_2: '',
        icebreaker_3: '',
        avatar_url:
          'https://images.unsplash.com/photo-1534528741775-53994a69daeb?auto=format&fit=crop&w=600&q=80',
        popped_count: 0,
        is_ghost: false,
      });
      setIsEditingProfile(true);
      setCurrentUser(null);
      return;
    }

    setCurrentUser(existingProfile);
    setPendingUser(null);
    setIsEditingProfile(false);
    setSimState((prev) => ({ ...prev, dayNumber: getCalendarDayNumber() }));
  }, []);

  // Handle Stripe redirect status & initial Supabase Auth session
  useEffect(() => {
    const params = new URLSearchParams(window.location.search);
    const checkout = params.get('checkout');
    if (checkout === 'success') {
      showToast('Payment completed! Your FLOAT perks have been credited.');
      window.history.replaceState({}, '', window.location.pathname);
    } else if (checkout === 'cancelled') {
      showToast('Checkout cancelled.');
      window.history.replaceState({}, '', window.location.pathname);
    }

    syncCloudSession();
    if (!supabase) return;
    const {
      data: { subscription },
    } = supabase.auth.onAuthStateChange((_event, session) => {
      if (session?.user) {
        syncCloudSession();
      } else if (!AuthService.getCurrentUser()) {
        setCurrentUser(null);
      }
    });
    return () => subscription.unsubscribe();
  }, [showToast, syncCloudSession]);

  // Refresh cloud counters & wallet
  useEffect(() => {
    if (backendMode !== 'cloud' || !currentUser?.id) return;
    let cancelled = false;
    Promise.all([
      SupabaseService.getUserMonetization(currentUser.id),
      SupabaseService.getReckoningQueue(currentUser.id),
      SupabaseService.getMatchesForUser(currentUser.id),
      SupabaseService.getProfileById(currentUser.id),
    ])
      .then(([mon, reck, matches, refreshedProfile]) => {
        if (cancelled) return;
        setCloudMonetization(mon);
        setCloudReckoningCount(reck.filter((r) => r.status === 'pending').length);
        setCloudMatchCount(matches.length);
        if (refreshedProfile) setCurrentUser(refreshedProfile);
      })
      .catch(() => {});
    return () => {
      cancelled = true;
    };
  }, [backendMode, currentUser?.id, storeTick]);

  const refreshStoreView = () => {
    setStoreTick((t) => t + 1);
    if (backendMode === 'sandbox') {
      const activeId = AuthService.getCurrentUserId();
      if (activeId) {
        setCurrentUser(DataService.getProfileById(activeId));
      }
    }
  };

  const handleSelectSandboxUser = (userId: string) => {
    if (!userId) {
      AuthService.signOut();
      setCurrentUser(null);
      setPendingUser(null);
      setIsEditingProfile(false);
      return;
    }
    setBackendMode('sandbox');
    const user = AuthService.signInAs(userId);
    setCurrentUser(user);
    setPendingUser(null);
    setIsEditingProfile(false);
    setActiveTab('discover');
    if (user) showToast(`Signed in as ${user.display_name} (Sandbox)`);
  };

  const handleSaveProfile = async (completedProfile: Profile) => {
    if (backendMode === 'cloud') {
      try {
        const saved = await SupabaseService.upsertProfile(completedProfile);
        setCurrentUser(saved);
        setPendingUser(null);
        setIsEditingProfile(false);
        setActiveTab('discover');
        showToast(`Profile saved for ${saved.display_name}`);
      } catch (err) {
        showToast((err as Error).message || 'Failed to save profile');
      }
      return;
    }

    const saved = DataService.upsertProfile(completedProfile);
    AuthService.signInAs(saved.id);
    setCurrentUser(saved);
    setPendingUser(null);
    setIsEditingProfile(false);
    setActiveTab('discover');
    showToast(`Profile saved for ${saved.display_name}`);
  };

  const handleSignOut = async () => {
    if (backendMode === 'cloud') {
      await SupabaseService.signOut();
    } else {
      AuthService.signOut();
    }
    setCurrentUser(null);
    setPendingUser(null);
    setIsEditingProfile(false);
    setSelectedMatchId(null);
    showToast('Signed out');
  };

  const handleTriggerSim = async (action: SimTriggerAction) => {
    if (backendMode === 'cloud') {
      if (action === '8PM' || action === '6PM') {
        try {
          await SupabaseService.runReckoning(simState.dayNumber);
          setSimState((s) => ({
            ...s,
            isReckoningTime: true,
            isEarlyBirdHour: action === '6PM',
          }));
          setActiveTab('matches');
          setStoreTick((t) => t + 1);
          showToast('Reckoning refreshed from Supabase!');
        } catch (err) {
          showToast((err as Error).message || 'Failed to run reckoning');
        }
      } else {
        setSimState((s) => ({
          ...s,
          dayNumber: s.dayNumber + 1,
          isReckoningTime: false,
          isEarlyBirdHour: false,
        }));
        setActiveTab('discover');
      }
      return;
    }

    if (action === '8PM') {
      const next = SchedulerService.advanceTo8PM(currentUser?.id);
      setSimState(next);
      setActiveTab('matches');
      setStoreTick((t) => t + 1);
      showToast('8:00 PM Reckoning triggered! Review your survivors.');
    } else if (action === '6PM') {
      const next = SchedulerService.advanceTo6PMEarlyBird(currentUser?.id);
      setSimState(next);
      setActiveTab('matches');
      setStoreTick((t) => t + 1);
      showToast('6:00 PM FLOAT+ Early Bird Reckoning unlocked!');
    } else if (action === 'NEW_DAY') {
      const next = SchedulerService.advanceNewDay();
      setSimState(next);
      setActiveTab('discover');
      setStoreTick((t) => t + 1);
      showToast(`Advanced to Day ${next.dayNumber} — 10 fresh picks generated.`);
    }
  };

  const handleResetSeed = () => {
    const freshDB = DataService.resetToSeed();
    setSimState(freshDB.simState);
    const activeId = AuthService.getCurrentUserId();
    const refreshedUser = activeId ? DataService.getProfileById(activeId) : null;
    setCurrentUser(refreshedUser);
    setPendingUser(null);
    setIsEditingProfile(false);
    setActiveTab('discover');
    setSelectedMatchId(null);
    setStoreTick((t) => t + 1);
    showToast('Database reset to original 20 seeded profiles.');
  };

  const pendingReckoningCount = useMemo(() => {
    if (!currentUser) return 0;
    if (backendMode === 'cloud') return cloudReckoningCount;
    return DataService.getReckoningQueue(currentUser.id).filter((r) => r.status === 'pending')
      .length;
  }, [currentUser, backendMode, cloudReckoningCount, simState, storeTick]);

  const matchCount = useMemo(() => {
    if (!currentUser) return 0;
    if (backendMode === 'cloud') return cloudMatchCount;
    return DataService.getMatchesForUser(currentUser.id).length;
  }, [currentUser, backendMode, cloudMatchCount, simState, storeTick]);

  const monetization = useMemo<MonetizationSummary>(() => {
    if (!currentUser) return DEFAULT_MONETIZATION;
    if (backendMode === 'cloud') return cloudMonetization;
    return DataService.getUserMonetization(currentUser.id);
  }, [currentUser, backendMode, cloudMonetization, simState, storeTick]);

  let activeScreen: React.ReactNode = null;

  if (isViewingSettings && currentUser) {
    activeScreen = (
      <AppSettingsScreen
        userId={currentUser.id}
        backendMode={backendMode}
        onClose={() => setIsViewingSettings(false)}
        onToast={showToast}
      />
    );
  } else if (isEditingProfile && (pendingUser || currentUser)) {
    const targetUser = (pendingUser || currentUser) as Profile;
    activeScreen = (
      <ProfileSetupScreen
        initialUser={targetUser}
        backendMode={backendMode}
        onSaveProfile={handleSaveProfile}
        onCancel={
          currentUser
            ? () => {
                setPendingUser(null);
                setIsEditingProfile(false);
              }
            : null
        }
        onToast={showToast}
      />
    );
  } else if (!currentUser) {
    activeScreen = (
      <LoginScreen
        onCloudAuthenticated={syncCloudSession}
        onToast={showToast}
      />
    );
  } else {
    activeScreen = (
      <div
        className="min-h-screen text-[#FAF8F5] pb-28 relative overflow-x-hidden"
        style={APP_BACKGROUND_STYLE}
      >
        <header className="sticky top-0 z-20 bg-[#06080D]/80 backdrop-blur-md border-b border-white/[0.06] px-4 sm:px-6 py-3">
          <div className="max-w-xl mx-auto flex items-center justify-between gap-3">
            <button
              type="button"
              onClick={() => setActiveTab('discover')}
              onDoubleClick={() => setShowSplash(true)}
              className="flex items-center gap-3 text-left group"
              title="Tap for Discover • Double-tap to replay Splash Screen"
            >
              <div className="w-10 h-10 rounded-full bg-[#090D16] border border-amber-300/25 flex items-center justify-center shadow-[0_0_18px_rgba(246,223,194,0.22)] group-hover:border-amber-300/50 transition">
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
            </button>

            <div className="flex items-center gap-2">
              <button
                type="button"
                onClick={() => setIsEditingProfile(true)}
                className="w-9 h-9 rounded-full bg-white/[0.06] hover:bg-white/[0.12] border border-white/10 flex items-center justify-center text-slate-200 transition"
                title="Edit Profile"
              >
                <span className="text-sm">⚙️</span>
              </button>

              <button
                type="button"
                onClick={() => handleTriggerSim(monetization.isFloatPlus ? '6PM' : '8PM')}
                className="relative w-9 h-9 rounded-full bg-white/[0.06] hover:bg-white/[0.12] border border-white/10 flex items-center justify-center text-slate-200 transition"
                title="8:00 PM Reckoning Notifications"
              >
                <Bell className="w-4 h-4 text-slate-200" />
                {pendingReckoningCount > 0 && (
                  <span className="absolute -top-0.5 -right-0.5 w-2.5 h-2.5 rounded-full bg-amber-400 ring-2 ring-[#06080D]" />
                )}
              </button>
            </div>
          </div>
        </header>

        {activeTab === 'discover' && (
          <TodayPopScreen
            currentUser={currentUser}
            backendMode={backendMode}
            simState={simState}
            monetization={monetization}
            onAdvanceTo8PM={() => handleTriggerSim('8PM')}
            onAdvanceTo6PM={() => handleTriggerSim('6PM')}
            onAdvanceNewDay={() => handleTriggerSim('NEW_DAY')}
            onOpenReckoning={() => setActiveTab('matches')}
            onOpenStore={() => setActiveTab('explore')}
            onProfileMutated={refreshStoreView}
            onToast={showToast}
          />
        )}

        {activeTab === 'chats' && (
          <MatchesAndChatScreen
            currentUser={currentUser}
            backendMode={backendMode}
            monetization={monetization}
            selectedMatchId={selectedMatchId}
            onSelectMatchId={setSelectedMatchId}
            onProfileMutated={refreshStoreView}
            onToast={showToast}
          />
        )}

        {activeTab === 'matches' && (
          <ReckoningScreen
            currentUser={currentUser}
            backendMode={backendMode}
            simState={simState}
            onAdvanceTo8PM={() => handleTriggerSim(monetization.isFloatPlus ? '6PM' : '8PM')}
            onOpenMatchChat={(matchId) => {
              setSelectedMatchId(matchId);
              setActiveTab('chats');
              showToast('Mutual Float! 72-hour chat window opened.');
            }}
            onProfileMutated={refreshStoreView}
            onToast={showToast}
          />
        )}

        {activeTab === 'explore' && (
          <PerksAndStoreScreen
            currentUser={currentUser}
            backendMode={backendMode}
            simState={simState}
            monetization={monetization}
            onProfileMutated={refreshStoreView}
            onToast={showToast}
          />
        )}

        {activeTab === 'profile' && (
          <ProfileScreen
            currentUser={currentUser}
            backendMode={backendMode}
            monetization={monetization}
            onEditProfile={() => setIsEditingProfile(true)}
            onOpenSettings={() => setIsViewingSettings(true)}
            onOpenStore={() => setActiveTab('explore')}
            onSignOut={handleSignOut}
            onProfileMutated={refreshStoreView}
            onToast={showToast}
          />
        )}

        <nav
          aria-label="Primary Bottom Navigation"
          className="fixed bottom-3 left-1/2 -translate-x-1/2 z-30 w-[calc(100%-1.5rem)] max-w-md rounded-full bg-[#0C101A]/90 backdrop-blur-xl border border-amber-200/15 shadow-[0_12px_40px_rgba(0,0,0,0.85)] px-2 py-1.5"
        >
          <div className="grid grid-cols-5 items-center text-center">
            <button
              type="button"
              onClick={() => setActiveTab('discover')}
              className={`flex flex-col items-center justify-center py-1.5 rounded-2xl transition ${
                activeTab === 'discover' ? 'text-amber-400' : 'text-slate-400 hover:text-slate-200'
              }`}
            >
              <span className="text-base leading-none">🏠</span>
              <span className="text-[10px] font-semibold mt-1">Discover</span>
            </button>

            <button
              type="button"
              onClick={() => setActiveTab('chats')}
              className={`relative flex flex-col items-center justify-center py-1.5 rounded-2xl transition ${
                activeTab === 'chats' ? 'text-amber-400' : 'text-slate-400 hover:text-slate-200'
              }`}
            >
              <div className="relative">
                <MessageCircle className="w-4 h-4" />
                {matchCount > 0 && (
                  <span className="absolute -top-1 -right-1.5 w-2 h-2 rounded-full bg-[#FF4D2D]" />
                )}
              </div>
              <span className="text-[10px] font-semibold mt-1">Chats</span>
            </button>

            <button
              type="button"
              onClick={() => setActiveTab('matches')}
              className={`relative flex flex-col items-center justify-center py-1.5 rounded-2xl transition ${
                activeTab === 'matches' ? 'text-amber-400' : 'text-slate-400 hover:text-slate-200'
              }`}
            >
              <div className="relative">
                <Heart className="w-4 h-4" />
                {pendingReckoningCount > 0 && (
                  <span className="absolute -top-1.5 -right-2.5 px-1 rounded-full bg-[#FF4D2D] text-white text-[8px] font-black leading-tight">
                    {pendingReckoningCount}
                  </span>
                )}
              </div>
              <span className="text-[10px] font-semibold mt-1">Matches</span>
            </button>

            <button
              type="button"
              onClick={() => setActiveTab('explore')}
              className={`flex flex-col items-center justify-center py-1.5 rounded-2xl transition ${
                activeTab === 'explore' ? 'text-amber-400' : 'text-slate-400 hover:text-slate-200'
              }`}
            >
              <Compass className="w-4 h-4" />
              <span className="text-[10px] font-semibold mt-1">Explore</span>
            </button>

            <button
              type="button"
              onClick={() => setActiveTab('profile')}
              className={`flex flex-col items-center justify-center py-1.5 rounded-2xl transition ${
                activeTab === 'profile' ? 'text-amber-400' : 'text-slate-400 hover:text-slate-200'
              }`}
            >
              <User className="w-4 h-4" />
              <span className="text-[10px] font-semibold mt-1">Profile</span>
            </button>
          </div>
        </nav>
      </div>
    );
  }

  return (
    <>
      {showSplash && <SplashScreen onComplete={() => setShowSplash(false)} />}

      {toast && (
        <div className="fixed top-4 left-1/2 -translate-x-1/2 z-50 bg-[#0F172A] text-[#FAF8F5] text-xs font-semibold px-4 py-2.5 rounded-full shadow-lg border border-amber-400/30">
          {toast}
        </div>
      )}

      {activeScreen}

      {isSandboxEnabled && backendMode === 'sandbox' && (
        <DevPanel
          currentUser={currentUser}
          simState={simState}
          onSwitchUser={handleSelectSandboxUser}
          onTriggerSim={handleTriggerSim}
          onResetSeed={handleResetSeed}
        />
      )}
    </>
  );
}

export default function App() {
  return (
    <ErrorBoundary>
      <AppShellContent />
    </ErrorBoundary>
  );
}

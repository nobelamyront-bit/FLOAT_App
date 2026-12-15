export type Gender = 'Woman' | 'Man' | 'Non-binary' | string;
export type Sexuality = 'Straight' | 'Gay' | 'Lesbian' | 'Bisexual' | 'Queer' | string;

export interface Profile {
  id: string;
  display_name: string;
  age: number;
  gender: Gender;
  sexuality: Sexuality;
  city: string;
  lat: number;
  lng: number;
  bio: string;
  icebreaker_1: string;
  icebreaker_2: string;
  icebreaker_3: string;
  avatar_url: string;
  photo_urls?: string[];
  verification_status?: 'unverified' | 'pending' | 'verified';
  verification_photo_url?: string;
  popped_count: number;
  is_ghost: boolean;
  created_at?: string;
}

export interface DailyPick {
  id: string;
  user_id: string;
  suggested_user_id: string;
  pick_date: number;
  order_index: number;
  is_popped: boolean;
  is_saved: boolean;
  is_wildcard: boolean;
  is_super_float?: boolean;
  decided_at?: string | null;
}

export type ReckoningStatus = 'pending' | 'accepted' | 'popped';

export interface ReckoningItem {
  id: string;
  user_id: string;
  suitor_id: string;
  day_number: number;
  is_mutual_float: boolean;
  is_fate_match: boolean;
  notification_text: string;
  expires_at: string;
  status: ReckoningStatus;
  created_at: string;
  resolved_at?: string;
}

export type CompatibilityStatus = 'pending_ai_test' | 'passed' | 'failed';
export type PartnerSimulationMode = 'auto' | 'pass' | 'fail';

export interface AIScenarioQuestion {
  id: string;
  scenario: string;
  options: string[];
}

export interface MatchRecord {
  id: string;
  user1_id: string;
  user2_id: string;
  created_at: string;
  chat_expires_at: string;
  is_fate_match: boolean;
  is_locked: boolean;
  compatibility_status: CompatibilityStatus;
  ai_questions: AIScenarioQuestion[];
  answers_by_user: Record<string, number[]>;
  compatibility_score: number | null;
}

export interface ChatMessage {
  id: string;
  match_id: string;
  sender_id: string;
  content: string;
  created_at: string;
}

export interface SubscriptionRecord {
  id: string;
  user_id: string;
  tier: string;
  expires_at: string;
}

export interface PopLogEntry {
  id: string;
  popper_id: string;
  popped_id: string;
  popped_at: string;
  shielded?: boolean;
}

export interface WalletState {
  bubbles: number;
  rewindsUsedOnDay: Record<number, boolean>;
  superFloatedOnDay: Record<number, boolean>;
  superFloatTargetsOnDay?: Record<number, string[]>;
  wildcardPassOnDay: Record<number, boolean>;
  popShieldExpiresAt: string | null;
  ghostExpiresAt: string | null;
  lastLookMatchIds: string[];
}

export interface MonetizationSummary {
  isFloatPlus: boolean;
  subscription: SubscriptionRecord | null;
  bubbles: number;
  rewindsUsedOnDay: Record<number, boolean>;
  superFloatedOnDay: Record<number, boolean>;
  wildcardPassOnDay: Record<number, boolean>;
  isGhostActive: boolean;
  ghostExpiresAt: string | null;
  isPopShieldActive: boolean;
  popShieldExpiresAt: string | null;
  lastLookMatchIds: string[];
}

export interface SimState {
  dayNumber: number;
  isReckoningTime: boolean;
  isEarlyBirdHour: boolean;
}

export interface AppSettings {
  min_age: number;
  max_age: number;
  max_distance_km: number;
  strict_orientation: boolean;
  sound_enabled: boolean;
  haptics_enabled: boolean;
  reckoning_reminders: boolean;
}

export interface FloatDatabase {
  profiles: Profile[];
  dailyPicks: DailyPick[];
  reckoningQueue: ReckoningItem[];
  matches: MatchRecord[];
  messages: ChatMessage[];
  subscriptions: SubscriptionRecord[];
  popLog: PopLogEntry[];
  wallets: Record<string, WalletState>;
  simState: SimState;
}

export type BubblePerkType = 'super_float' | 'pop_shield' | 'wildcard_pass';

export type AppTab = 'discover' | 'chats' | 'matches' | 'explore' | 'profile';

export type SimTriggerAction = '8PM' | '6PM' | 'NEW_DAY';

export type BackendMode = 'cloud' | 'sandbox';

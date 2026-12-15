import { supabase } from '../lib/supabase';
import type {
  AIScenarioQuestion,
  BubblePerkType,
  ChatMessage,
  DailyPick,
  MatchRecord,
  MonetizationSummary,
  Profile,
  AppSettings,
  ReckoningItem,
  SubscriptionRecord,
} from '../types';

function mapWalletRow(
  row: Record<string, unknown> | null,
  sub: SubscriptionRecord | null
): MonetizationSummary {
  const now = Date.now();
  const ghostExpiresAt = (row?.ghost_expires_at as string | null) ?? null;
  const popShieldExpiresAt = (row?.pop_shield_expires_at as string | null) ?? null;

  return {
    isFloatPlus: Boolean(sub && new Date(sub.expires_at).getTime() > now),
    subscription: sub,
    bubbles: typeof row?.bubbles === 'number' ? row.bubbles : 3,
    rewindsUsedOnDay: (row?.rewinds_used_on_day as Record<number, boolean>) || {},
    superFloatedOnDay: (row?.super_floated_on_day as Record<number, boolean>) || {},
    wildcardPassOnDay: (row?.wildcard_pass_on_day as Record<number, boolean>) || {},
    isGhostActive: Boolean(ghostExpiresAt) && new Date(ghostExpiresAt as string).getTime() > now,
    ghostExpiresAt,
    isPopShieldActive:
      Boolean(popShieldExpiresAt) && new Date(popShieldExpiresAt as string).getTime() > now,
    popShieldExpiresAt,
    lastLookMatchIds: (row?.last_look_match_ids as string[]) || [],
  };
}

export const SupabaseService = {
  async getSession() {
    if (!supabase) return null;
    const { data } = await supabase.auth.getSession();
    return data.session;
  },

  async signInWithPassword(email: string, password: string) {
    if (!supabase) throw new Error('Supabase not configured');
    const { data, error } = await supabase.auth.signInWithPassword({ email, password });
    if (error) throw error;
    return data;
  },

  async signUpWithPassword(email: string, password: string) {
    if (!supabase) throw new Error('Supabase not configured');
    const { data, error } = await supabase.auth.signUp({ email, password });
    if (error) throw error;
    return data;
  },

  async signInWithMagicLink(email: string) {
    if (!supabase) throw new Error('Supabase not configured');
    const { error } = await supabase.auth.signInWithOtp({
      email,
      options: { emailRedirectTo: window.location.origin },
    });
    if (error) throw error;
  },

  async signOut() {
    if (!supabase) return;
    await supabase.auth.signOut();
  },

  async getProfileById(id: string): Promise<Profile | null> {
    if (!supabase) return null;
    const { data, error } = await supabase.from('profiles').select('*').eq('id', id).maybeSingle();
    if (error) throw error;
    return data as Profile | null;
  },

  async getUserSettings(id: string): Promise<AppSettings | null> {
    if (!supabase) return null;
    const { data, error } = await supabase
      .from('user_settings')
      .select('*')
      .eq('user_id', id)
      .maybeSingle();
    if (error) throw error;
    return data as AppSettings | null;
  },

  async upsertUserSettings(id: string, settings: AppSettings): Promise<AppSettings> {
    if (!supabase) throw new Error('Supabase not configured');
    const { data, error } = await supabase
      .from('user_settings')
      .upsert({ user_id: id, ...settings, updated_at: new Date().toISOString() }, { onConflict: 'user_id' })
      .select('*')
      .single();
    if (error) throw error;
    return data as AppSettings;
  },

  async getProfilesMap(ids: string[]): Promise<Record<string, Profile>> {
    if (!supabase || ids.length === 0) return {};
    const unique = Array.from(new Set(ids));
    const { data, error } = await supabase.from('profiles').select('*').in('id', unique);
    if (error) throw error;
    return ((data as Profile[]) || []).reduce<Record<string, Profile>>((acc, p) => {
      acc[p.id] = p;
      return acc;
    }, {});
  },

  async upsertProfile(profile: Profile): Promise<Profile> {
    if (!supabase) throw new Error('Supabase not configured');
    const { data: sessionData, error: sessionError } = await supabase.auth.getSession();
    if (sessionError) throw sessionError;
    const authenticatedUserId = sessionData.session?.user.id;
    if (!authenticatedUserId) {
      throw new Error('Your session expired. Sign in again before creating a profile.');
    }
    const payload = {
      id: authenticatedUserId,
      display_name: profile.display_name,
      age: profile.age,
      gender: profile.gender,
      sexuality: profile.sexuality,
      city: profile.city,
      lat: profile.lat,
      lng: profile.lng,
      bio: profile.bio,
      icebreaker_1: profile.icebreaker_1,
      icebreaker_2: profile.icebreaker_2,
      icebreaker_3: profile.icebreaker_3,
      avatar_url: profile.avatar_url,
      photo_urls: profile.photo_urls ?? [profile.avatar_url].filter(Boolean),
      verification_status: profile.verification_status ?? 'unverified',
      verification_photo_url: profile.verification_photo_url ?? null,
    };
    let result = await supabase
      .from('profiles')
      .upsert(payload, { onConflict: 'id' })
      .select()
      .single();

    if (result.error) {
      const message = `${result.error.message || ''} ${result.error.details || ''}`;
      const isMissingPhotoSchema =
        message.includes('photo_urls') ||
        message.includes('verification_status') ||
        message.includes('verification_photo_url');
      if (isMissingPhotoSchema) {
        const { photo_urls: _photoUrls, verification_status: _status, verification_photo_url: _verificationPhoto, ...legacyPayload } =
          payload;
        result = await supabase
          .from('profiles')
          .upsert(legacyPayload, { onConflict: 'id' })
          .select()
          .single();
      }
    }
    if (result.error) throw result.error;
    return result.data as Profile;
  },

  async uploadAvatar(userId: string, file: File): Promise<string> {
    if (!supabase) throw new Error('Supabase not configured');
    const ext = file.name.split('.').pop()?.toLowerCase() || 'jpg';
    const path = `${userId}/avatar_${Date.now()}.${ext}`;
    const { error } = await supabase.storage.from('avatars').upload(path, file, {
      upsert: true,
      contentType: file.type || 'image/jpeg',
    });
    if (error) throw error;
    const { data } = supabase.storage.from('avatars').getPublicUrl(path);
    return data.publicUrl;
  },

  async getDailyPicks(dayNumber: number): Promise<DailyPick[]> {
    if (!supabase) return [];
    const { data, error } = await supabase.rpc('generate_daily_picks', {
      p_day_number: dayNumber,
    });
    if (error) throw error;
    return (data as DailyPick[]) || [];
  },

  async saveDecision(pickId: string, decision: 'pop' | 'float'): Promise<DailyPick> {
    if (!supabase) throw new Error('Supabase not configured');
    const { data, error } = await supabase.rpc('decide_daily_pick', {
      p_pick_id: pickId,
      p_decision: decision,
    });
    if (error) throw error;
    return data as DailyPick;
  },

  async runReckoning(dayNumber: number): Promise<ReckoningItem[]> {
    if (!supabase) return [];
    const { data, error } = await supabase.rpc('run_reckoning_for_user', {
      p_day_number: dayNumber,
    });
    if (error) throw error;
    return (data as ReckoningItem[]) || [];
  },

  async getReckoningQueue(userId: string): Promise<ReckoningItem[]> {
    if (!supabase) return [];
    const { data, error } = await supabase
      .from('reckoning_queue')
      .select('*')
      .eq('user_id', userId)
      .order('created_at', { ascending: false });
    if (error) throw error;
    return (data as ReckoningItem[]) || [];
  },

  async resolveReckoningItem(
    itemId: string,
    decision: 'accept' | 'pop'
  ): Promise<{ item: ReckoningItem | null; match: MatchRecord | null }> {
    if (!supabase) throw new Error('Supabase not configured');
    const { data, error } = await supabase.rpc('resolve_reckoning_item', {
      p_item_id: itemId,
      p_decision: decision,
    });
    if (error) throw error;
    const result = data as { item: ReckoningItem | null; match: MatchRecord | null };
    return result;
  },

  async getMatchesForUser(userId: string): Promise<MatchRecord[]> {
    if (!supabase) return [];
    const { data, error } = await supabase
      .from('matches')
      .select('*')
      .or(`user1_id.eq.${userId},user2_id.eq.${userId}`)
      .order('created_at', { ascending: false });
    if (error) throw error;
    return (data as MatchRecord[]) || [];
  },

  async generateMatchAIQuestions(
    matchId: string,
    forceRegenerate = false
  ): Promise<AIScenarioQuestion[]> {
    if (!supabase) throw new Error('Supabase not configured');
    const { data, error } = await supabase.functions.invoke('ai-compatibility', {
      body: { matchId, forceRegenerate },
    });
    if (error) throw error;
    return ((data as { questions?: AIScenarioQuestion[] })?.questions || []) as AIScenarioQuestion[];
  },

  async submitCompatibilityAnswers(matchId: string, answers: number[]): Promise<MatchRecord> {
    if (!supabase) throw new Error('Supabase not configured');
    const { data, error } = await supabase.rpc('submit_compatibility_answers', {
      p_match_id: matchId,
      p_answers: answers,
    });
    if (error) throw error;
    return data as MatchRecord;
  },

  async unlockMatchChat(matchId: string, quizSummary: string): Promise<MatchRecord> {
    if (!supabase) throw new Error('Supabase not configured');
    const { data, error } = await supabase.rpc('unlock_match_chat', {
      p_match_id: matchId,
      p_quiz_summary: quizSummary,
    });
    if (error) throw error;
    return data as MatchRecord;
  },

  async getMessages(matchId: string): Promise<ChatMessage[]> {
    if (!supabase) return [];
    const { data, error } = await supabase
      .from('messages')
      .select('*')
      .eq('match_id', matchId)
      .order('created_at', { ascending: true });
    if (error) throw error;
    return (data as ChatMessage[]) || [];
  },

  async sendMessage(matchId: string, senderId: string, content: string): Promise<ChatMessage> {
    if (!supabase) throw new Error('Supabase not configured');
    const { data, error } = await supabase
      .from('messages')
      .insert({ match_id: matchId, sender_id: senderId, content: content.trim() })
      .select()
      .single();
    if (error) throw error;
    return data as ChatMessage;
  },

  subscribeToMatchMessages(matchId: string, onMessage: (msg: ChatMessage) => void): () => void {
    if (!supabase) return () => {};
    const channel = supabase
      .channel(`match_messages_${matchId}`)
      .on(
        'postgres_changes',
        {
          event: 'INSERT',
          schema: 'public',
          table: 'messages',
          filter: `match_id=eq.${matchId}`,
        },
        (payload) => {
          onMessage(payload.new as ChatMessage);
        }
      )
      .subscribe();

    return () => {
      supabase?.removeChannel(channel);
    };
  },

  async getUserMonetization(userId: string): Promise<MonetizationSummary> {
    if (!supabase) return mapWalletRow(null, null);
    const [{ data: sub }, { data: wallet }] = await Promise.all([
      supabase
        .from('subscriptions')
        .select('*')
        .eq('user_id', userId)
        .gt('expires_at', new Date().toISOString())
        .maybeSingle(),
      supabase.from('wallets').select('*').eq('user_id', userId).maybeSingle(),
    ]);
    return mapWalletRow(
      (wallet as Record<string, unknown> | null) ?? null,
      (sub as SubscriptionRecord | null) ?? null
    );
  },

  async spendBubblesForPerk(perkType: BubblePerkType, dayNumber: number) {
    if (!supabase) throw new Error('Supabase not configured');
    const { error } = await supabase.rpc('spend_bubbles_for_perk', {
      p_perk_type: perkType,
      p_day_number: dayNumber,
    });
    if (error) throw error;
  },

  async rewindLastPop(dayNumber: number): Promise<string> {
    if (!supabase) throw new Error('Supabase not configured');
    const { data, error } = await supabase.rpc('rewind_last_pop', {
      p_day_number: dayNumber,
    });
    if (error) throw error;
    return data as string;
  },

  async toggleGhostFloat(): Promise<void> {
    if (!supabase) throw new Error('Supabase not configured');
    const { error } = await supabase.rpc('toggle_ghost_float');
    if (error) throw error;
  },

  async getWhoPoppedMe(userId: string): Promise<Array<{ id: string; popper: Profile; popped_at: string }>> {
    if (!supabase) return [];
    const { data, error } = await supabase
      .from('pop_log')
      .select('id, popper_id, popped_at')
      .eq('popped_id', userId)
      .order('popped_at', { ascending: false })
      .limit(12);
    if (error || !data) return [];

    const popperIds = data.map((d) => d.popper_id as string);
    const profiles = await this.getProfilesMap(popperIds);
    return data
      .map((entry) => ({
        id: entry.id as string,
        popper: profiles[entry.popper_id as string],
        popped_at: entry.popped_at as string,
      }))
      .filter((item): item is { id: string; popper: Profile; popped_at: string } =>
        Boolean(item.popper)
      );
  },

  async createCheckoutSession(params: {
    productKey:
      | 'float_plus_monthly'
      | 'float_plus_quarterly'
      | 'bubbles_5'
      | 'bubbles_15'
      | 'last_look';
    matchId?: string;
    icebreakerText?: string;
  }): Promise<string> {
    if (!supabase) throw new Error('Supabase not configured');
    const { data, error } = await supabase.functions.invoke('create-checkout', {
      body: {
        ...params,
        successUrl: `${window.location.origin}/?checkout=success`,
      },
    });
    if (error) throw error;
    const url = (data as { url?: string })?.url;
    if (!url) throw new Error('Paystack checkout URL not returned');
    return url;
  },

  async reportAndBlockUser(targetUserId: string, reason: string, block = true): Promise<void> {
    if (!supabase) throw new Error('Supabase not configured');
    const { error } = await supabase.rpc('report_and_block_user', {
      p_target_user_id: targetUserId,
      p_reason: reason,
      p_block: block,
    });
    if (error) throw error;
  },
};

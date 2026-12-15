import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/float_models.dart';

class CloudSupabaseService {
  SupabaseClient get _client => Supabase.instance.client;

  Session? get currentSession => _client.auth.currentSession;
  Stream<AuthState> get authStateChanges => _client.auth.onAuthStateChange;

  Future<AuthResponse> signInWithPassword(String email, String password) =>
      _client.auth.signInWithPassword(email: email, password: password);

  Future<AuthResponse> signUpWithPassword(String email, String password) =>
      _client.auth.signUp(email: email, password: password);

  Future<void> signInWithMagicLink(String email) =>
      _client.auth.signInWithOtp(email: email);

  Future<void> signOut() => _client.auth.signOut();

  Future<Profile?> getProfileById(String id) async {
    final data = await _client.from('profiles').select().eq('id', id).maybeSingle();
    if (data == null) return null;
    return Profile.fromJson(data);
  }

  Future<Map<String, Profile>> getProfilesMap(List<String> ids) async {
    final unique = ids.toSet().toList();
    if (unique.isEmpty) return {};
    final data = await _client.from('profiles').select().inFilter('id', unique);
    final result = <String, Profile>{};
    for (final row in data) {
      final p = Profile.fromJson(row);
      result[p.id] = p;
    }
    return result;
  }

  Future<Profile> upsertProfile(Profile profile) async {
    final authenticatedUserId = _client.auth.currentSession?.user.id;
    if (authenticatedUserId == null) {
      throw Exception('Your session expired. Sign in again before creating a profile.');
    }
    final payload = {
      'id': authenticatedUserId,
      'display_name': profile.displayName,
      'age': profile.age,
      'gender': profile.gender,
      'sexuality': profile.sexuality,
      'city': profile.city,
      'lat': profile.lat,
      'lng': profile.lng,
      'bio': profile.bio,
      'icebreaker_1': profile.icebreaker1,
      'icebreaker_2': profile.icebreaker2,
      'icebreaker_3': profile.icebreaker3,
      'avatar_url': profile.avatarUrl,
      'photo_urls': profile.photoUrls,
      'verification_status': profile.verificationStatus,
      'verification_photo_url': profile.verificationPhotoUrl,
    };
    try {
      final data = await _client
          .from('profiles')
          .upsert(payload, onConflict: 'id')
          .select()
          .single();
      return Profile.fromJson(data);
    } catch (error) {
      final message = error.toString();
      final isMissingPhotoSchema = message.contains('photo_urls') ||
          message.contains('verification_status') ||
          message.contains('verification_photo_url');
      if (!isMissingPhotoSchema) rethrow;

      final legacyPayload = Map<String, dynamic>.from(payload)
        ..remove('photo_urls')
        ..remove('verification_status')
        ..remove('verification_photo_url');
      final data = await _client
          .from('profiles')
          .upsert(legacyPayload, onConflict: 'id')
          .select()
          .single();
      return Profile.fromJson(data);
    }
  }

  Future<String> uploadAvatarBytes(String userId, Uint8List bytes, String ext) async {
    final path = '$userId/avatar_${DateTime.now().millisecondsSinceEpoch}.$ext';
    await _client.storage.from('avatars').uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(upsert: true, contentType: 'image/$ext'),
        );
    return _client.storage.from('avatars').getPublicUrl(path);
  }

  Future<AppSettings?> getUserSettings(String userId) async {
    final data =
        await _client.from('user_settings').select().eq('user_id', userId).maybeSingle();
    if (data == null) return null;
    return AppSettings.fromJson(data);
  }

  Future<AppSettings> upsertUserSettings(String userId, AppSettings settings) async {
    final payload = {
      'user_id': userId,
      ...settings.toJson(),
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
    final data = await _client
        .from('user_settings')
        .upsert(payload, onConflict: 'user_id')
        .select()
        .single();
    return AppSettings.fromJson(data);
  }

  Future<List<DailyPick>> getDailyPicks(int dayNumber) async {
    final data = await _client.rpc('generate_daily_picks', params: {'p_day_number': dayNumber});
    return (data as List<dynamic>)
        .map((e) => DailyPick.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<DailyPick> saveDecision(String pickId, String decision) async {
    final data = await _client.rpc(
      'decide_daily_pick',
      params: {'p_pick_id': pickId, 'p_decision': decision},
    );
    return DailyPick.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<List<ReckoningItem>> runReckoning(int dayNumber) async {
    final data =
        await _client.rpc('run_reckoning_for_user', params: {'p_day_number': dayNumber});
    return (data as List<dynamic>)
        .map((e) => ReckoningItem.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<List<ReckoningItem>> getReckoningQueue(String userId) async {
    final data = await _client
        .from('reckoning_queue')
        .select()
        .eq('user_id', userId)
        .order('created_at', ascending: false);
    return data.map(ReckoningItem.fromJson).toList();
  }

  Future<MatchRecord?> resolveReckoningItem(String itemId, String decision) async {
    final data = await _client.rpc(
      'resolve_reckoning_item',
      params: {'p_item_id': itemId, 'p_decision': decision},
    );
    final map = Map<String, dynamic>.from(data as Map);
    final matchRaw = map['match'];
    if (matchRaw == null) return null;
    return MatchRecord.fromJson(Map<String, dynamic>.from(matchRaw as Map));
  }

  Future<List<MatchRecord>> getMatchesForUser(String userId) async {
    final data = await _client
        .from('matches')
        .select()
        .or('user1_id.eq.$userId,user2_id.eq.$userId')
        .order('created_at', ascending: false);
    return data.map(MatchRecord.fromJson).toList();
  }

  Future<List<AIScenarioQuestion>> generateMatchAIQuestions(
    String matchId, {
    bool forceRegenerate = false,
  }) async {
    final res = await _client.functions.invoke(
      'ai-compatibility',
      body: {'matchId': matchId, 'forceRegenerate': forceRegenerate},
    );
    if (res.status >= 400 || res.data is! Map) {
      throw Exception('AI generation failed (status ${res.status})');
    }
    final payload = Map<String, dynamic>.from(res.data as Map);
    final raw = (payload['questions'] as List<dynamic>?) ?? [];
    final questions = raw
        .map((e) => AIScenarioQuestion.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    if (questions.length < 3) {
      throw Exception('AI returned incomplete scenario set');
    }
    return questions;
  }

  Future<MatchRecord> submitCompatibilityAnswers(String matchId, List<int> answers) async {
    final data = await _client.rpc(
      'submit_compatibility_answers',
      params: {'p_match_id': matchId, 'p_answers': answers},
    );
    return MatchRecord.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<MatchRecord> unlockMatchChat(String matchId, String quizSummary) async {
    final data = await _client.rpc(
      'unlock_match_chat',
      params: {'p_match_id': matchId, 'p_quiz_summary': quizSummary},
    );
    return MatchRecord.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<List<ChatMessage>> getMessages(String matchId) async {
    final data = await _client
        .from('messages')
        .select()
        .eq('match_id', matchId)
        .order('created_at', ascending: true);
    return data.map(ChatMessage.fromJson).toList();
  }

  Future<ChatMessage> sendMessage(String matchId, String senderId, String content) async {
    final data = await _client
        .from('messages')
        .insert({'match_id': matchId, 'sender_id': senderId, 'content': content.trim()})
        .select()
        .single();
    return ChatMessage.fromJson(data);
  }

  Stream<List<ChatMessage>> subscribeMatchMessages(String matchId) {
    return _client
        .from('messages')
        .stream(primaryKey: ['id'])
        .eq('match_id', matchId)
        .order('created_at', ascending: true)
        .map((rows) => rows.map(ChatMessage.fromJson).toList());
  }

  Future<MonetizationSummary> getUserMonetization(String userId) async {
    final subFuture = _client
        .from('subscriptions')
        .select()
        .eq('user_id', userId)
        .gt('expires_at', DateTime.now().toUtc().toIso8601String())
        .maybeSingle();
    final walletFuture = _client.from('wallets').select().eq('user_id', userId).maybeSingle();

    final sub = await subFuture;
    final wallet = await walletFuture;

    final now = DateTime.now();
    final ghostAt = wallet?['ghost_expires_at'] as String?;
    final shieldAt = wallet?['pop_shield_expires_at'] as String?;

    Map<int, bool> parseDayFlags(dynamic raw) {
      if (raw is! Map) return {};
      return raw.map((k, v) => MapEntry(int.tryParse(k.toString()) ?? 1, v == true));
    }

    return MonetizationSummary(
      isFloatPlus: sub != null,
      bubbles: (wallet?['bubbles'] as num?)?.toInt() ?? 3,
      rewindsUsedOnDay: parseDayFlags(wallet?['rewinds_used_on_day']),
      superFloatedOnDay: parseDayFlags(wallet?['super_floated_on_day']),
      wildcardPassOnDay: parseDayFlags(wallet?['wildcard_pass_on_day']),
      isGhostActive: ghostAt != null && DateTime.tryParse(ghostAt)?.isAfter(now) == true,
      isPopShieldActive: shieldAt != null && DateTime.tryParse(shieldAt)?.isAfter(now) == true,
      lastLookMatchIds:
          ((wallet?['last_look_match_ids'] as List<dynamic>?) ?? []).map((e) => e.toString()).toList(),
    );
  }

  Future<void> spendBubblesForPerk(BubblePerkType perk, int dayNumber) async {
    final perkKey = switch (perk) {
      BubblePerkType.superFloat => 'super_float',
      BubblePerkType.popShield => 'pop_shield',
      BubblePerkType.wildcardPass => 'wildcard_pass',
    };
    await _client.rpc(
      'spend_bubbles_for_perk',
      params: {'p_perk_type': perkKey, 'p_day_number': dayNumber},
    );
  }

  Future<void> rewindLastPop(int dayNumber) async {
    await _client.rpc('rewind_last_pop', params: {'p_day_number': dayNumber});
  }

  Future<void> toggleGhostFloat() async {
    await _client.rpc('toggle_ghost_float');
  }

  Future<List<PopLogDisplayEntry>> getWhoPoppedMe(String userId) async {
    final rows = await _client
        .from('pop_log')
        .select('id, popper_id, popped_at')
        .eq('popped_id', userId)
        .order('popped_at', ascending: false)
        .limit(12);
    final ids = rows.map((r) => r['popper_id'] as String).toList();
    final map = await getProfilesMap(ids);
    return rows
        .map((r) {
          final popper = map[r['popper_id']];
          if (popper == null) return null;
          return PopLogDisplayEntry(
            id: r['id'] as String,
            popper: popper,
            poppedAt: r['popped_at'] as String,
          );
        })
        .whereType<PopLogDisplayEntry>()
        .toList();
  }

  Future<String> createPaystackCheckout({
    required String productKey,
    String? matchId,
    String? icebreakerText,
  }) async {
    final res = await _client.functions.invoke(
      'create-checkout',
      body: {
        'productKey': productKey,
        'matchId': ?matchId,
        'icebreakerText': ?icebreakerText,
        'successUrl': 'https://zar-float.vercel.app/?checkout=success',
      },
    );
    final data = Map<String, dynamic>.from(res.data as Map);
    final url = data['url'] as String?;
    if (url == null || url.isEmpty) {
      throw Exception('Paystack checkout URL not returned');
    }
    return url;
  }

  Future<void> reportAndBlockUser(String targetUserId, String reason) async {
    await _client.rpc(
      'report_and_block_user',
      params: {'p_target_user_id': targetUserId, 'p_reason': reason, 'p_block': true},
    );
  }
}

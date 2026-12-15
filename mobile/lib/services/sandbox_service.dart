import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import '../data/seed_profiles.dart';
import '../models/float_models.dart';
import '../utils/compatibility.dart';

const String _sandboxDbKey = 'float_flutter_db_v1';
const String _sandboxAuthKey = 'float_flutter_auth_v1';

class _WalletRecord {
  int bubbles;
  Map<String, bool> rewindsUsedOnDay;
  Map<String, bool> superFloatedOnDay;
  Map<String, List<String>> superFloatTargetsOnDay;
  Map<String, bool> wildcardPassOnDay;
  String? popShieldExpiresAt;
  String? ghostExpiresAt;
  List<String> lastLookMatchIds;

  _WalletRecord({
    this.bubbles = 3,
    Map<String, bool>? rewindsUsedOnDay,
    Map<String, bool>? superFloatedOnDay,
    Map<String, List<String>>? superFloatTargetsOnDay,
    Map<String, bool>? wildcardPassOnDay,
    this.popShieldExpiresAt,
    this.ghostExpiresAt,
    List<String>? lastLookMatchIds,
  })  : rewindsUsedOnDay = rewindsUsedOnDay ?? {},
        superFloatedOnDay = superFloatedOnDay ?? {},
        superFloatTargetsOnDay = superFloatTargetsOnDay ?? {},
        wildcardPassOnDay = wildcardPassOnDay ?? {},
        lastLookMatchIds = lastLookMatchIds ?? [];

  bool get isPopShieldActive =>
      popShieldExpiresAt != null &&
      DateTime.tryParse(popShieldExpiresAt!)?.isAfter(DateTime.now()) == true;

  bool get isGhostActive =>
      ghostExpiresAt != null &&
      DateTime.tryParse(ghostExpiresAt!)?.isAfter(DateTime.now()) == true;

  factory _WalletRecord.fromJson(Map<String, dynamic> json) {
    final targetsRaw = (json['superFloatTargetsOnDay'] as Map<String, dynamic>?) ?? {};
    return _WalletRecord(
      bubbles: (json['bubbles'] as num?)?.toInt() ?? 3,
      rewindsUsedOnDay: ((json['rewindsUsedOnDay'] as Map<String, dynamic>?) ?? {})
          .map((k, v) => MapEntry(k, v == true)),
      superFloatedOnDay: ((json['superFloatedOnDay'] as Map<String, dynamic>?) ?? {})
          .map((k, v) => MapEntry(k, v == true)),
      superFloatTargetsOnDay: targetsRaw.map(
        (k, v) => MapEntry(k, (v as List<dynamic>).map((e) => e.toString()).toList()),
      ),
      wildcardPassOnDay: ((json['wildcardPassOnDay'] as Map<String, dynamic>?) ?? {})
          .map((k, v) => MapEntry(k, v == true)),
      popShieldExpiresAt: json['popShieldExpiresAt'] as String?,
      ghostExpiresAt: json['ghostExpiresAt'] as String?,
      lastLookMatchIds:
          ((json['lastLookMatchIds'] as List<dynamic>?) ?? []).map((e) => e.toString()).toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'bubbles': bubbles,
        'rewindsUsedOnDay': rewindsUsedOnDay,
        'superFloatedOnDay': superFloatedOnDay,
        'superFloatTargetsOnDay': superFloatTargetsOnDay,
        'wildcardPassOnDay': wildcardPassOnDay,
        'popShieldExpiresAt': popShieldExpiresAt,
        'ghostExpiresAt': ghostExpiresAt,
        'lastLookMatchIds': lastLookMatchIds,
      };
}

class SandboxService {
  SharedPreferences? _prefs;
  List<Profile> _profiles = [];
  List<DailyPick> _dailyPicks = [];
  List<ReckoningItem> _reckoningQueue = [];
  List<MatchRecord> _matches = [];
  List<ChatMessage> _messages = [];
  final Map<String, String> _subscriptions = {}; // userId -> expiresAt ISO
  final List<Map<String, String>> _popLog = [];
  final Map<String, _WalletRecord> _wallets = {};
  SimState _simState = const SimState();
  String? _currentUserId;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    _currentUserId = _prefs?.getString(_sandboxAuthKey);
    final raw = _prefs?.getString(_sandboxDbKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        _profiles = ((decoded['profiles'] as List<dynamic>?) ?? [])
            .map((e) => Profile.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        if (_profiles.isEmpty) {
          _profiles = List<Profile>.from(seedProfiles);
        }
        _dailyPicks = ((decoded['dailyPicks'] as List<dynamic>?) ?? [])
            .map((e) => DailyPick.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        _reckoningQueue = ((decoded['reckoningQueue'] as List<dynamic>?) ?? [])
            .map((e) => ReckoningItem.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        _matches = ((decoded['matches'] as List<dynamic>?) ?? [])
            .map((e) => MatchRecord.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        _messages = ((decoded['messages'] as List<dynamic>?) ?? [])
            .map((e) => ChatMessage.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        final subsRaw = (decoded['subscriptions'] as Map<String, dynamic>?) ?? {};
        _subscriptions
          ..clear()
          ..addAll(subsRaw.map((k, v) => MapEntry(k, v.toString())));
        final popRaw = (decoded['popLog'] as List<dynamic>?) ?? [];
        _popLog
          ..clear()
          ..addAll(popRaw.map((e) => Map<String, String>.from(e as Map)));
        final walletsRaw = (decoded['wallets'] as Map<String, dynamic>?) ?? {};
        _wallets
          ..clear()
          ..addAll(
            walletsRaw.map(
              (k, v) => MapEntry(k, _WalletRecord.fromJson(Map<String, dynamic>.from(v as Map))),
            ),
          );
        if (decoded['simState'] is Map) {
          _simState = SimState.fromJson(Map<String, dynamic>.from(decoded['simState'] as Map));
        }
        return;
      } catch (_) {
        // Fall through to seed reset
      }
    }
    await resetToSeed();
  }

  Future<void> _persist() async {
    await _prefs?.setString(
      _sandboxDbKey,
      jsonEncode({
        'profiles': _profiles.map((p) => p.toJson()).toList(),
        'dailyPicks': _dailyPicks.map((p) => p.toJson()).toList(),
        'reckoningQueue': _reckoningQueue.map((r) => r.toJson()).toList(),
        'matches': _matches.map((m) => m.toJson()).toList(),
        'messages': _messages.map((m) => m.toJson()).toList(),
        'subscriptions': _subscriptions,
        'popLog': _popLog,
        'wallets': _wallets.map((k, v) => MapEntry(k, v.toJson())),
        'simState': _simState.toJson(),
      }),
    );
  }

  Future<void> resetToSeed() async {
    _profiles = List<Profile>.from(seedProfiles);
    _dailyPicks = [];
    _reckoningQueue = [];
    _matches = [];
    _messages = [];
    _subscriptions.clear();
    _popLog.clear();
    _wallets.clear();
    _simState = const SimState();
    await _persist();
  }

  List<Profile> get profiles => List.unmodifiable(_profiles);
  SimState get simState => _simState;
  String? get currentUserId => _currentUserId;

  Profile? getProfileById(String id) {
    for (final p in _profiles) {
      if (p.id == id) return p;
    }
    return null;
  }

  Map<String, Profile> getProfilesMap() => {for (final p in _profiles) p.id: p};

  Future<Profile?> signInAs(String userId) async {
    _currentUserId = userId;
    await _prefs?.setString(_sandboxAuthKey, userId);
    return getProfileById(userId);
  }

  Future<void> signOut() async {
    _currentUserId = null;
    await _prefs?.remove(_sandboxAuthKey);
  }

  Profile createNewDraftProfile(String name) {
    return Profile(
      id: 'usr_custom_${DateTime.now().millisecondsSinceEpoch}',
      displayName: name,
      age: 27,
      gender: 'Woman',
      sexuality: 'Straight',
      city: 'Brooklyn, NY',
      lat: 40.6782,
      lng: -73.9442,
      bio: '',
      icebreaker1: '',
      icebreaker2: '',
      icebreaker3: '',
      avatarUrl:
          'https://images.unsplash.com/photo-1534528741775-53994a69daeb?auto=format&fit=crop&w=600&q=80',
    );
  }

  Future<Profile> upsertProfile(Profile profile) async {
    final idx = _profiles.indexWhere((p) => p.id == profile.id);
    if (idx >= 0) {
      _profiles[idx] = profile;
    } else {
      _profiles.insert(0, profile);
    }
    await _persist();
    return profile;
  }

  MonetizationSummary getUserMonetization(String userId) {
    final subIso = _subscriptions[userId];
    final isPlus = subIso != null && DateTime.tryParse(subIso)?.isAfter(DateTime.now()) == true;
    final wallet = _wallets[userId] ?? _WalletRecord();

    return MonetizationSummary(
      isFloatPlus: isPlus,
      bubbles: wallet.bubbles,
      rewindsUsedOnDay:
          wallet.rewindsUsedOnDay.map((k, v) => MapEntry(int.tryParse(k) ?? 1, v)),
      superFloatedOnDay:
          wallet.superFloatedOnDay.map((k, v) => MapEntry(int.tryParse(k) ?? 1, v)),
      wildcardPassOnDay:
          wallet.wildcardPassOnDay.map((k, v) => MapEntry(int.tryParse(k) ?? 1, v)),
      isGhostActive: wallet.isGhostActive,
      isPopShieldActive: wallet.isPopShieldActive,
      lastLookMatchIds: List.unmodifiable(wallet.lastLookMatchIds),
    );
  }

  Future<void> simulatePurchaseFloatPlus(String userId, {bool quarterly = false}) async {
    final days = quarterly ? 90 : 30;
    _subscriptions[userId] = DateTime.now().add(Duration(days: days)).toIso8601String();
    await _persist();
  }

  Future<void> simulatePurchaseBubbles(String userId, int count) async {
    final wallet = _wallets.putIfAbsent(userId, () => _WalletRecord());
    wallet.bubbles += count;
    await _persist();
  }

  Future<bool> toggleGhostFloat(String userId) async {
    final wallet = _wallets.putIfAbsent(userId, () => _WalletRecord());
    final currentlyActive = wallet.isGhostActive;
    wallet.ghostExpiresAt =
        currentlyActive ? null : DateTime.now().add(const Duration(days: 7)).toIso8601String();
    final idx = _profiles.indexWhere((p) => p.id == userId);
    if (idx >= 0) {
      _profiles[idx] = _profiles[idx].copyWith(isGhost: !currentlyActive);
    }
    await _persist();
    return !currentlyActive;
  }

  Future<String?> spendBubblesForPerk(String userId, BubblePerkType perk, int dayNumber) async {
    final wallet = _wallets.putIfAbsent(userId, () => _WalletRecord());
    final cost = switch (perk) {
      BubblePerkType.superFloat => 1,
      BubblePerkType.popShield => 2,
      BubblePerkType.wildcardPass => 3,
    };
    if (wallet.bubbles < cost) return 'Not enough Bubbles';
    wallet.bubbles -= cost;

    final dayKey = dayNumber.toString();
    if (perk == BubblePerkType.superFloat) {
      wallet.superFloatedOnDay[dayKey] = true;
      final me = getProfileById(userId);
      final targets = _profiles.where((p) => p.id != userId).toList()
        ..sort((a, b) {
          final ca = me != null && isMutuallyCompatibleOrientation(me, a) ? 1 : 0;
          final cb = me != null && isMutuallyCompatibleOrientation(me, b) ? 1 : 0;
          return cb.compareTo(ca);
        });
      final targetIds = targets.take(5).map((p) => p.id).toList();
      wallet.superFloatTargetsOnDay[dayKey] = targetIds;

      for (final targetId in targetIds) {
        final targetPicks =
            _dailyPicks.where((p) => p.userId == targetId && p.pickDate == dayNumber).toList();
        if (targetPicks.isEmpty) continue;
        final existingIdx = _dailyPicks.indexWhere(
          (p) => p.userId == targetId && p.pickDate == dayNumber && p.suggestedUserId == userId,
        );
        if (existingIdx >= 0) {
          _dailyPicks[existingIdx] =
              _dailyPicks[existingIdx].copyWith(isSuperFloat: true, orderIndex: -1);
        } else {
          final replaceCandidate = targetPicks.reversed
              .cast<DailyPick?>()
              .firstWhere((p) => p != null && !p.isPopped && !p.isSaved, orElse: () => null);
          if (replaceCandidate != null) {
            final rIdx = _dailyPicks.indexWhere((p) => p.id == replaceCandidate.id);
            if (rIdx >= 0) {
              _dailyPicks[rIdx] = DailyPick(
                id: 'pick_sf_${targetId}_d${dayNumber}_$userId',
                userId: targetId,
                suggestedUserId: userId,
                pickDate: dayNumber,
                orderIndex: -1,
                isSuperFloat: true,
              );
            }
          }
        }
      }
    } else if (perk == BubblePerkType.popShield) {
      wallet.popShieldExpiresAt = DateTime.now().add(const Duration(hours: 24)).toIso8601String();
    } else if (perk == BubblePerkType.wildcardPass) {
      wallet.wildcardPassOnDay[dayKey] = true;
      final existing =
          _dailyPicks.where((p) => p.userId == userId && p.pickDate == dayNumber).toList();
      final alreadyIds = existing.map((p) => p.suggestedUserId).toSet()..add(userId);
      final extras = _profiles.where((p) => !alreadyIds.contains(p.id)).take(5).toList();
      for (var i = 0; i < extras.length; i++) {
        _dailyPicks.add(
          DailyPick(
            id: 'pick_wcpass_${userId}_d${dayNumber}_${extras[i].id}',
            userId: userId,
            suggestedUserId: extras[i].id,
            pickDate: dayNumber,
            orderIndex: existing.length + i,
            isWildcard: true,
          ),
        );
      }
    }

    await _persist();
    return null;
  }

  Future<List<DailyPick>> getDailyPicks(String userId, int dayNumber) async {
    final existing = _dailyPicks
        .where((p) => p.userId == userId && p.pickDate == dayNumber)
        .toList()
      ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
    if (existing.isNotEmpty) return existing;

    final me = getProfileById(userId);
    final myTags = me?.tags.toSet() ?? <String>{};
    final isWeeklyWildcard = dayNumber % 7 == 1;
    final dayKey = dayNumber.toString();
    final seenIds = _dailyPicks
        .where((pick) => pick.userId == userId && pick.pickDate < dayNumber)
        .map((pick) => pick.suggestedUserId)
        .toSet();

    final superFloatSenders = <String>{};
    for (final entry in _wallets.entries) {
      if (entry.key != userId &&
          entry.value.superFloatedOnDay[dayKey] == true &&
          entry.value.superFloatTargetsOnDay[dayKey]?.contains(userId) == true) {
        superFloatSenders.add(entry.key);
      }
    }

    final scored = _profiles.where((p) => p.id != userId).map((cand) {
      final shared = cand.tags.where(myTags.contains).length;
      final orientBonus = me != null && isMutuallyCompatibleOrientation(me, cand) ? 1000 : 0;
      final proxBonus = calculateProximityScore(me, cand);
      final sfBonus = superFloatSenders.contains(cand.id) ? 5000 : 0;
      final hash = (cand.id.codeUnitAt(cand.id.length - 1) + dayNumber * 7) % 10;
      return (
        cand: cand,
        shared: shared,
        isSf: superFloatSenders.contains(cand.id),
        score: sfBonus +
            orientBonus +
            shared * 10 +
            proxBonus +
            hash +
            (seenIds.contains(cand.id) ? 0 : 400),
      );
    }).toList()
      ..sort((a, b) => b.score.compareTo(a.score));

    final top9 = scored.take(9).toList();
    final rest = scored.skip(9).toList()..sort((a, b) => a.shared.compareTo(b.shared));
    final wildcard = rest.isNotEmpty ? rest.first : (scored.length > 9 ? scored[9] : null);

    final selected = [
      for (final item in top9) (cand: item.cand, isWildcard: false, isSf: item.isSf),
      if (wildcard != null)
        (cand: wildcard.cand, isWildcard: isWeeklyWildcard, isSf: wildcard.isSf),
    ].take(10).toList();

    final created = <DailyPick>[];
    for (var i = 0; i < selected.length; i++) {
      final item = selected[i];
      created.add(
        DailyPick(
          id: 'pick_${userId}_d${dayNumber}_${item.cand.id}',
          userId: userId,
          suggestedUserId: item.cand.id,
          pickDate: dayNumber,
          orderIndex: i,
          isWildcard: item.isWildcard,
          isSuperFloat: item.isSf,
        ),
      );
    }

    _dailyPicks.addAll(created);
    await _persist();
    return created;
  }

  Future<void> saveDecision(String pickId, String decision) async {
    final idx = _dailyPicks.indexWhere((p) => p.id == pickId);
    if (idx < 0) return;

    final pick = _dailyPicks[idx];
    final wasPopped = pick.isPopped;
    _dailyPicks[idx] = pick.copyWith(
      isPopped: decision == 'pop',
      isSaved: decision == 'float',
      decidedAt: DateTime.now().toIso8601String(),
    );

    if (decision == 'pop' && !wasPopped) {
      final shielded = _wallets[pick.suggestedUserId]?.isPopShieldActive ?? false;
      if (!shielded) {
        final targetIdx = _profiles.indexWhere((p) => p.id == pick.suggestedUserId);
        if (targetIdx >= 0) {
          _profiles[targetIdx] =
              _profiles[targetIdx].copyWith(poppedCount: _profiles[targetIdx].poppedCount + 1);
        }
      }
      _popLog.add({
        'id': 'pop_${DateTime.now().millisecondsSinceEpoch}_${Random().nextInt(9999)}',
        'popper_id': pick.userId,
        'popped_id': pick.suggestedUserId,
        'popped_at': DateTime.now().toIso8601String(),
      });
    }
    await _persist();
  }

  Future<String?> rewindLastPop(String userId, int dayNumber) async {
    final wallet = _wallets.putIfAbsent(userId, () => _WalletRecord());
    final dayKey = dayNumber.toString();
    if (wallet.rewindsUsedOnDay[dayKey] == true) {
      return 'Daily Rewind already used today';
    }
    final popped = _dailyPicks
        .where((p) => p.userId == userId && p.pickDate == dayNumber && p.isPopped)
        .toList();
    if (popped.isEmpty) return 'No popped balloons to rewind today';

    final target = popped.last;
    final pIdx = _dailyPicks.indexWhere((p) => p.id == target.id);
    if (pIdx >= 0) {
      _dailyPicks[pIdx] = _dailyPicks[pIdx].copyWith(
        isPopped: false,
        isSaved: false,
        decidedAt: null,
      );
    }

    final shielded = _wallets[target.suggestedUserId]?.isPopShieldActive ?? false;
    final cIdx = _profiles.indexWhere((p) => p.id == target.suggestedUserId);
    if (!shielded && cIdx >= 0 && _profiles[cIdx].poppedCount > 0) {
      _profiles[cIdx] =
          _profiles[cIdx].copyWith(poppedCount: _profiles[cIdx].poppedCount - 1);
    }

    wallet.rewindsUsedOnDay[dayKey] = true;
    await _persist();
    return null;
  }

  List<PopLogDisplayEntry> getWhoPoppedMe(String userId) {
    final real = _popLog
        .where((e) => e['popped_id'] == userId)
        .map((e) {
          final popper = getProfileById(e['popper_id'] ?? '');
          if (popper == null) return null;
          return PopLogDisplayEntry(
            id: e['id'] ?? '',
            popper: popper,
            poppedAt: e['popped_at'] ?? '',
          );
        })
        .whereType<PopLogDisplayEntry>()
        .toList();
    if (real.isNotEmpty) return real;

    return _profiles
        .where((p) => p.id != userId)
        .skip(12)
        .take(3)
        .map(
          (p) => PopLogDisplayEntry(
            id: 'seed_pop_${userId}_${p.id}',
            popper: p,
            poppedAt: DateTime.now().subtract(const Duration(hours: 2)).toIso8601String(),
          ),
        )
        .toList();
  }

  Future<void> advanceToReckoning(String? activeUserId, {required bool earlyBird}) async {
    _simState = _simState.copyWith(isReckoningTime: true, isEarlyBirdHour: earlyBird);
    if (activeUserId != null) {
      await _runReckoningForUser(activeUserId, _simState.dayNumber);
    }
    await _persist();
  }

  Future<void> advanceNewDay() async {
    _simState = _simState.copyWith(
      dayNumber: _simState.dayNumber + 1,
      isReckoningTime: false,
      isEarlyBirdHour: false,
    );
    await _persist();
  }

  Future<void> _runReckoningForUser(String userId, int dayNumber) async {
    final me = getProfileById(userId);
    final myPicks = _dailyPicks.where((p) => p.userId == userId && p.pickDate == dayNumber);
    final mySaved = myPicks.where((p) => p.isSaved).toList();
    final mySavedIds = mySaved.map((p) => p.suggestedUserId).toSet();
    final myWildcardIds = mySaved.where((p) => p.isWildcard).map((p) => p.suggestedUserId).toSet();
    final myPoppedIds = myPicks.where((p) => p.isPopped).map((p) => p.suggestedUserId).toSet();

    final realAdmirers = _dailyPicks
        .where((p) => p.suggestedUserId == userId && p.pickDate == dayNumber && p.isSaved)
        .map((p) => p.userId);
    final suitorPool = <String>{...realAdmirers};

    final savedList = mySavedIds.toList();
    for (var i = 0; i < savedList.length; i++) {
      if (i % 3 != 2 || myWildcardIds.contains(savedList[i])) {
        suitorPool.add(savedList[i]);
      }
    }

    final extras = _profiles
        .where((p) => p.id != userId && !myPoppedIds.contains(p.id) && !suitorPool.contains(p.id))
        .toList()
      ..sort((a, b) {
        final ca = me != null && isMutuallyCompatibleOrientation(me, a) ? 1 : 0;
        final cb = me != null && isMutuallyCompatibleOrientation(me, b) ? 1 : 0;
        return cb.compareTo(ca);
      });
    for (final c in extras.take(2)) {
      suitorPool.add(c.id);
    }

    final existingKeys = _reckoningQueue
        .map((r) => '${r.userId}_${r.suitorId}_${r.dayNumber}')
        .toSet();
    final now = DateTime.now();

    for (final suitorId in suitorPool) {
      final key = '${userId}_${suitorId}_$dayNumber';
      if (existingKeys.contains(key)) continue;
      final suitor = getProfileById(suitorId);
      final isMutual = mySavedIds.contains(suitorId);
      final isFate = isMutual && myWildcardIds.contains(suitorId);
      _reckoningQueue.add(
        ReckoningItem(
          id: 'reck_${userId}_${suitorId}_d$dayNumber',
          userId: userId,
          suitorId: suitorId,
          dayNumber: dayNumber,
          isMutualFloat: isMutual,
          isFateMatch: isFate,
          notificationText: isFate
              ? "✨ FATE MATCH! ${suitor?.displayName ?? 'Your Wildcard'} floated you back!"
              : "${suitor?.displayName ?? 'Someone'} didn't pop and wants to connect with you...",
          expiresAt: now.add(const Duration(hours: 24)).toIso8601String(),
          status: 'pending',
          createdAt: now.toIso8601String(),
        ),
      );
      existingKeys.add(key);
    }
  }

  List<ReckoningItem> getReckoningQueue(String userId) =>
      _reckoningQueue.where((r) => r.userId == userId).toList();

  Future<MatchRecord?> resolveReckoningItem(String itemId, String decision) async {
    final idx = _reckoningQueue.indexWhere((r) => r.id == itemId);
    if (idx < 0) return null;

    final item = _reckoningQueue[idx];
    _reckoningQueue[idx] = item.copyWith(
      status: decision == 'accept' ? 'accepted' : 'popped',
      resolvedAt: DateTime.now().toIso8601String(),
    );

    MatchRecord? created;
    if (decision == 'pop' && item.status != 'popped') {
      final shielded = _wallets[item.suitorId]?.isPopShieldActive ?? false;
      if (!shielded) {
        final tIdx = _profiles.indexWhere((p) => p.id == item.suitorId);
        if (tIdx >= 0) {
          _profiles[tIdx] =
              _profiles[tIdx].copyWith(poppedCount: _profiles[tIdx].poppedCount + 1);
        }
      }
      _popLog.add({
        'id': 'pop_reck_${DateTime.now().millisecondsSinceEpoch}_${Random().nextInt(9999)}',
        'popper_id': item.userId,
        'popped_id': item.suitorId,
        'popped_at': DateTime.now().toIso8601String(),
      });
    } else if (decision == 'accept') {
      final existing = _matches.cast<MatchRecord?>().firstWhere(
            (m) =>
                m != null &&
                ((m.user1Id == item.userId && m.user2Id == item.suitorId) ||
                    (m.user1Id == item.suitorId && m.user2Id == item.userId)),
            orElse: () => null,
          );
      if (existing != null) {
        created = existing;
      } else {
        final now = DateTime.now();
        final questions = generateFallbackQuestions(
          getProfileById(item.userId),
          getProfileById(item.suitorId),
        );
        created = MatchRecord(
          id: 'match_${now.millisecondsSinceEpoch}_${Random().nextInt(9999)}',
          user1Id: item.userId,
          user2Id: item.suitorId,
          createdAt: now.toIso8601String(),
          chatExpiresAt: now.add(const Duration(hours: 72)).toIso8601String(),
          isFateMatch: item.isFateMatch,
          compatibilityStatus: 'pending_ai_test',
          aiQuestions: questions,
        );
        _matches.insert(0, created);
      }
    }

    await _persist();
    return created;
  }

  List<AIScenarioQuestion> generateFallbackQuestions(Profile? a, Profile? b) {
    final seedA = a != null && a.id.isNotEmpty ? a.id.codeUnitAt(a.id.length - 1) : 1;
    final seedB = b != null && b.id.isNotEmpty ? b.id.codeUnitAt(b.id.length - 1) : 2;
    final offset = (seedA + seedB) % fallbackCompatibilityScenarios.length;
    return [0, 1, 2].map((i) {
      final item =
          fallbackCompatibilityScenarios[(i + offset) % fallbackCompatibilityScenarios.length];
      return AIScenarioQuestion(
        id: 'ai_fb_${DateTime.now().millisecondsSinceEpoch}_$i',
        scenario: item.scenario,
        options: item.options,
      );
    }).toList();
  }

  Future<MatchRecord?> submitCompatibilityAnswers(
    String matchId,
    String userId,
    List<int> answers,
    PartnerSimulationMode simMode,
  ) async {
    final idx = _matches.indexWhere((m) => m.id == matchId);
    if (idx < 0) return null;

    final match = _matches[idx];
    final partnerId = match.user1Id == userId ? match.user2Id : match.user1Id;
    final updatedAnswers = Map<String, List<int>>.from(match.answersByUser)
      ..[userId] = answers;

    if (!updatedAnswers.containsKey(partnerId) && match.aiQuestions.length == 3) {
      final userA = getProfileById(userId);
      final userB = getProfileById(partnerId);
      final sharedTags = userA != null && userB != null
          ? userB.tags.where(userA.tags.toSet().contains).length
          : 0;
      updatedAnswers[partnerId] = List.generate(3, (qIdx) {
        final mine = answers[qIdx];
        if (simMode == PartnerSimulationMode.pass) return mine;
        if (simMode == PartnerSimulationMode.fail) return (mine + 1) % 3;
        final shouldAlign = (match.isFateMatch || sharedTags >= 1) ? qIdx < 2 : qIdx == 0;
        return shouldAlign ? mine : (mine + 1) % 3;
      });
    }

    final a1 = updatedAnswers[match.user1Id];
    final a2 = updatedAnswers[match.user2Id];
    var status = 'pending_ai_test';
    int? score;
    var expiresAt = match.chatExpiresAt;

    if (a1 != null && a2 != null && match.aiQuestions.length == 3) {
      var matchedCount = 0;
      for (var i = 0; i < 3; i++) {
        if (a1[i] == a2[i]) matchedCount++;
      }
      score = matchedCount;
      if (matchedCount >= 2) {
        status = 'passed';
        expiresAt = DateTime.now().add(const Duration(hours: 72)).toIso8601String();
        _messages.add(
          ChatMessage(
            id: 'msg_ai_pass_${DateTime.now().millisecondsSinceEpoch}',
            matchId: match.id,
            senderId: partnerId,
            content:
                "🎉 We scored $matchedCount/3 on the AI Compatibility Check! Glad we're on the same wavelength—what's your week looking like?",
            createdAt: DateTime.now().toIso8601String(),
          ),
        );
      } else {
        status = 'failed';
      }
    }

    _matches[idx] = MatchRecord(
      id: match.id,
      user1Id: match.user1Id,
      user2Id: match.user2Id,
      createdAt: match.createdAt,
      chatExpiresAt: expiresAt,
      isFateMatch: match.isFateMatch,
      isLocked: match.isLocked,
      compatibilityStatus: status,
      aiQuestions: match.aiQuestions,
      answersByUser: updatedAnswers,
      compatibilityScore: score,
    );
    await _persist();
    return _matches[idx];
  }

  Future<void> retryCompatibilityTest(String matchId, Profile? a, Profile? b) async {
    final idx = _matches.indexWhere((m) => m.id == matchId);
    if (idx < 0) return;
    final m = _matches[idx];
    _matches[idx] = MatchRecord(
      id: m.id,
      user1Id: m.user1Id,
      user2Id: m.user2Id,
      createdAt: m.createdAt,
      chatExpiresAt: m.chatExpiresAt,
      isFateMatch: m.isFateMatch,
      isLocked: m.isLocked,
      compatibilityStatus: 'pending_ai_test',
      aiQuestions: generateFallbackQuestions(a, b),
    );
    await _persist();
  }

  List<MatchRecord> getMatchesForUser(String userId) =>
      _matches.where((m) => m.user1Id == userId || m.user2Id == userId).toList();

  List<ChatMessage> getMessages(String matchId) =>
      _messages.where((m) => m.matchId == matchId).toList();

  Future<void> sendMessage(String matchId, String senderId, String content) async {
    final trimmed = content.trim();
    if (trimmed.isEmpty) return;
    _messages.add(
      ChatMessage(
        id: 'msg_${DateTime.now().millisecondsSinceEpoch}_${Random().nextInt(999)}',
        matchId: matchId,
        senderId: senderId,
        content: trimmed,
        createdAt: DateTime.now().toIso8601String(),
      ),
    );
    await _persist();
  }

  Future<void> expireMatchChat(String matchId) async {
    final idx = _matches.indexWhere((m) => m.id == matchId);
    if (idx < 0) return;
    final m = _matches[idx];
    _matches[idx] = MatchRecord(
      id: m.id,
      user1Id: m.user1Id,
      user2Id: m.user2Id,
      createdAt: m.createdAt,
      chatExpiresAt: DateTime.now().subtract(const Duration(minutes: 1)).toIso8601String(),
      isFateMatch: m.isFateMatch,
      isLocked: true,
      compatibilityStatus: m.compatibilityStatus,
      aiQuestions: m.aiQuestions,
      answersByUser: m.answersByUser,
      compatibilityScore: m.compatibilityScore,
    );
    await _persist();
  }

  Future<void> unlockMatchChat(String matchId, String userId, String quizSummary) async {
    final idx = _matches.indexWhere((m) => m.id == matchId);
    if (idx < 0) return;
    final m = _matches[idx];
    _matches[idx] = MatchRecord(
      id: m.id,
      user1Id: m.user1Id,
      user2Id: m.user2Id,
      createdAt: m.createdAt,
      chatExpiresAt: DateTime.now().add(const Duration(hours: 72)).toIso8601String(),
      isFateMatch: m.isFateMatch,
      isLocked: false,
      compatibilityStatus: m.compatibilityStatus,
      aiQuestions: m.aiQuestions,
      answersByUser: m.answersByUser,
      compatibilityScore: m.compatibilityScore,
    );
    await sendMessage(
      matchId,
      userId,
      '🔓 Unlocked our chat via the 3-Question Compatibility Quiz! ($quizSummary)',
    );
  }

  Future<void> simulatePurchaseLastLook(
    String userId,
    String matchId,
    String icebreakerText,
  ) async {
    final wallet = _wallets.putIfAbsent(userId, () => _WalletRecord());
    if (!wallet.lastLookMatchIds.contains(matchId)) {
      wallet.lastLookMatchIds.add(matchId);
    }
    await sendMessage(matchId, userId, '✨ [LAST LOOK ICEBREAKER]: $icebreakerText');
  }
}

enum AppTab { discover, chats, matches, explore, profile }

enum BubblePerkType { superFloat, popShield, wildcardPass }
enum BackendMode { cloud, sandbox }
enum PartnerSimulationMode { auto, pass, fail }

class AppSettings {
  final int minAge;
  final int maxAge;
  final int maxDistanceKm;
  final bool strictOrientation;
  final bool soundEnabled;
  final bool hapticsEnabled;
  final bool reckoningReminders;

  const AppSettings({
    this.minAge = 18,
    this.maxAge = 60,
    this.maxDistanceKm = 50,
    this.strictOrientation = true,
    this.soundEnabled = true,
    this.hapticsEnabled = true,
    this.reckoningReminders = true,
  });

  AppSettings copyWith({
    int? minAge,
    int? maxAge,
    int? maxDistanceKm,
    bool? strictOrientation,
    bool? soundEnabled,
    bool? hapticsEnabled,
    bool? reckoningReminders,
  }) =>
      AppSettings(
        minAge: minAge ?? this.minAge,
        maxAge: maxAge ?? this.maxAge,
        maxDistanceKm: maxDistanceKm ?? this.maxDistanceKm,
        strictOrientation: strictOrientation ?? this.strictOrientation,
        soundEnabled: soundEnabled ?? this.soundEnabled,
        hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
        reckoningReminders: reckoningReminders ?? this.reckoningReminders,
      );

  factory AppSettings.fromJson(Map<String, dynamic> json) => AppSettings(
        minAge: ((json['min_age'] as num?)?.toInt() ?? 18).clamp(18, 99),
        maxAge: ((json['max_age'] as num?)?.toInt() ?? 60).clamp(18, 99),
        maxDistanceKm: ((json['max_distance_km'] as num?)?.toInt() ?? 50).clamp(5, 500),
        strictOrientation: (json['strict_orientation'] as bool?) ?? true,
        soundEnabled: (json['sound_enabled'] as bool?) ?? true,
        hapticsEnabled: (json['haptics_enabled'] as bool?) ?? true,
        reckoningReminders: (json['reckoning_reminders'] as bool?) ?? true,
      );

  Map<String, dynamic> toJson() => {
        'min_age': minAge,
        'max_age': maxAge,
        'max_distance_km': maxDistanceKm,
        'strict_orientation': strictOrientation,
        'sound_enabled': soundEnabled,
        'haptics_enabled': hapticsEnabled,
        'reckoning_reminders': reckoningReminders,
      };
}

class Profile {
  final String id;
  final String displayName;
  final int age;
  final String gender;
  final String sexuality;
  final String city;
  final double lat;
  final double lng;
  final String bio;
  final String icebreaker1;
  final String icebreaker2;
  final String icebreaker3;
  final String avatarUrl;
  final List<String> photoUrls;
  final String verificationStatus;
  final String? verificationPhotoUrl;
  final int poppedCount;
  final bool isGhost;
  final String? createdAt;

  const Profile({
    required this.id,
    required this.displayName,
    required this.age,
    required this.gender,
    required this.sexuality,
    required this.city,
    required this.lat,
    required this.lng,
    required this.bio,
    required this.icebreaker1,
    required this.icebreaker2,
    required this.icebreaker3,
    required this.avatarUrl,
    this.photoUrls = const [],
    this.verificationStatus = 'unverified',
    this.verificationPhotoUrl,
    this.poppedCount = 0,
    this.isGhost = false,
    this.createdAt,
  });

  List<String> get tags =>
      [icebreaker1, icebreaker2, icebreaker3].where((t) => t.trim().isNotEmpty).toList();

  Profile copyWith({
    String? displayName,
    int? age,
    String? gender,
    String? sexuality,
    String? city,
    double? lat,
    double? lng,
    String? bio,
    String? icebreaker1,
    String? icebreaker2,
    String? icebreaker3,
    String? avatarUrl,
    List<String>? photoUrls,
    String? verificationStatus,
    String? verificationPhotoUrl,
    int? poppedCount,
    bool? isGhost,
  }) {
    return Profile(
      id: id,
      displayName: displayName ?? this.displayName,
      age: age ?? this.age,
      gender: gender ?? this.gender,
      sexuality: sexuality ?? this.sexuality,
      city: city ?? this.city,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      bio: bio ?? this.bio,
      icebreaker1: icebreaker1 ?? this.icebreaker1,
      icebreaker2: icebreaker2 ?? this.icebreaker2,
      icebreaker3: icebreaker3 ?? this.icebreaker3,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      photoUrls: photoUrls ?? this.photoUrls,
      verificationStatus: verificationStatus ?? this.verificationStatus,
      verificationPhotoUrl: verificationPhotoUrl ?? this.verificationPhotoUrl,
      poppedCount: poppedCount ?? this.poppedCount,
      isGhost: isGhost ?? this.isGhost,
      createdAt: createdAt,
    );
  }

  factory Profile.fromJson(Map<String, dynamic> json) {
    return Profile(
      id: json['id'] as String,
      displayName: (json['display_name'] as String?) ?? 'FLOAT Member',
      age: (json['age'] as num?)?.toInt() ?? 27,
      gender: (json['gender'] as String?) ?? 'Woman',
      sexuality: (json['sexuality'] as String?) ?? 'Straight',
      city: (json['city'] as String?) ?? 'Brooklyn, NY',
      lat: (json['lat'] as num?)?.toDouble() ?? 40.7128,
      lng: (json['lng'] as num?)?.toDouble() ?? -74.0060,
      bio: (json['bio'] as String?) ?? '',
      icebreaker1: (json['icebreaker_1'] as String?) ?? '',
      icebreaker2: (json['icebreaker_2'] as String?) ?? '',
      icebreaker3: (json['icebreaker_3'] as String?) ?? '',
      avatarUrl: (json['avatar_url'] as String?) ?? '',
      photoUrls: ((json['photo_urls'] as List<dynamic>?) ?? const [])
          .map((e) => e.toString())
          .toList(),
      verificationStatus: (json['verification_status'] as String?) ?? 'unverified',
      verificationPhotoUrl: json['verification_photo_url'] as String?,
      poppedCount: (json['popped_count'] as num?)?.toInt() ?? 0,
      isGhost: (json['is_ghost'] as bool?) ?? false,
      createdAt: json['created_at'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'display_name': displayName,
        'age': age,
        'gender': gender,
        'sexuality': sexuality,
        'city': city,
        'lat': lat,
        'lng': lng,
        'bio': bio,
        'icebreaker_1': icebreaker1,
        'icebreaker_2': icebreaker2,
        'icebreaker_3': icebreaker3,
        'avatar_url': avatarUrl,
        'photo_urls': photoUrls,
        'verification_status': verificationStatus,
        'verification_photo_url': verificationPhotoUrl,
        'popped_count': poppedCount,
        'is_ghost': isGhost,
        'created_at': createdAt,
      };
}

class DailyPick {
  final String id;
  final String userId;
  final String suggestedUserId;
  final int pickDate;
  final int orderIndex;
  final bool isPopped;
  final bool isSaved;
  final bool isWildcard;
  final bool isSuperFloat;
  final String? decidedAt;

  const DailyPick({
    required this.id,
    required this.userId,
    required this.suggestedUserId,
    required this.pickDate,
    required this.orderIndex,
    this.isPopped = false,
    this.isSaved = false,
    this.isWildcard = false,
    this.isSuperFloat = false,
    this.decidedAt,
  });

  factory DailyPick.fromJson(Map<String, dynamic> json) => DailyPick(
        id: json['id'] as String,
        userId: json['user_id'] as String,
        suggestedUserId: json['suggested_user_id'] as String,
        pickDate: (json['pick_date'] as num).toInt(),
        orderIndex: (json['order_index'] as num?)?.toInt() ?? 0,
        isPopped: (json['is_popped'] as bool?) ?? false,
        isSaved: (json['is_saved'] as bool?) ?? false,
        isWildcard: (json['is_wildcard'] as bool?) ?? false,
        isSuperFloat: (json['is_super_float'] as bool?) ?? false,
        decidedAt: json['decided_at'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'user_id': userId,
        'suggested_user_id': suggestedUserId,
        'pick_date': pickDate,
        'order_index': orderIndex,
        'is_popped': isPopped,
        'is_saved': isSaved,
        'is_wildcard': isWildcard,
        'is_super_float': isSuperFloat,
        'decided_at': decidedAt,
      };

  DailyPick copyWith({
    bool? isPopped,
    bool? isSaved,
    bool? isWildcard,
    bool? isSuperFloat,
    int? orderIndex,
    String? decidedAt,
  }) => DailyPick(
        id: id,
        userId: userId,
        suggestedUserId: suggestedUserId,
        pickDate: pickDate,
        orderIndex: orderIndex ?? this.orderIndex,
        isPopped: isPopped ?? this.isPopped,
        isSaved: isSaved ?? this.isSaved,
        isWildcard: isWildcard ?? this.isWildcard,
        isSuperFloat: isSuperFloat ?? this.isSuperFloat,
        decidedAt: decidedAt,
      );
}

class ReckoningItem {
  final String id;
  final String userId;
  final String suitorId;
  final int dayNumber;
  final bool isMutualFloat;
  final bool isFateMatch;
  final String notificationText;
  final String expiresAt;
  final String status;
  final String createdAt;
  final String? resolvedAt;

  const ReckoningItem({
    required this.id,
    required this.userId,
    required this.suitorId,
    required this.dayNumber,
    required this.isMutualFloat,
    required this.isFateMatch,
    required this.notificationText,
    required this.expiresAt,
    required this.status,
    required this.createdAt,
    this.resolvedAt,
  });

  factory ReckoningItem.fromJson(Map<String, dynamic> json) => ReckoningItem(
        id: json['id'] as String,
        userId: json['user_id'] as String,
        suitorId: json['suitor_id'] as String,
        dayNumber: (json['day_number'] as num).toInt(),
        isMutualFloat: (json['is_mutual_float'] as bool?) ?? false,
        isFateMatch: (json['is_fate_match'] as bool?) ?? false,
        notificationText: (json['notification_text'] as String?) ?? '',
        expiresAt: json['expires_at'] as String,
        status: (json['status'] as String?) ?? 'pending',
        createdAt: json['created_at'] as String,
        resolvedAt: json['resolved_at'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'user_id': userId,
        'suitor_id': suitorId,
        'day_number': dayNumber,
        'is_mutual_float': isMutualFloat,
        'is_fate_match': isFateMatch,
        'notification_text': notificationText,
        'expires_at': expiresAt,
        'status': status,
        'created_at': createdAt,
        'resolved_at': resolvedAt,
      };

  ReckoningItem copyWith({String? status, String? resolvedAt}) => ReckoningItem(
        id: id,
        userId: userId,
        suitorId: suitorId,
        dayNumber: dayNumber,
        isMutualFloat: isMutualFloat,
        isFateMatch: isFateMatch,
        notificationText: notificationText,
        expiresAt: expiresAt,
        status: status ?? this.status,
        createdAt: createdAt,
        resolvedAt: resolvedAt,
      );
}

class AIScenarioQuestion {
  final String id;
  final String scenario;
  final List<String> options;

  const AIScenarioQuestion({
    required this.id,
    required this.scenario,
    required this.options,
  });

  factory AIScenarioQuestion.fromJson(Map<String, dynamic> json) => AIScenarioQuestion(
        id: (json['id'] as String?) ?? 'q',
        scenario: (json['scenario'] as String?) ?? '',
        options: ((json['options'] as List<dynamic>?) ?? []).map((e) => e.toString()).toList(),
      );
}

class MatchRecord {
  final String id;
  final String user1Id;
  final String user2Id;
  final String createdAt;
  final String chatExpiresAt;
  final bool isFateMatch;
  final bool isLocked;
  final String compatibilityStatus;
  final List<AIScenarioQuestion> aiQuestions;
  final Map<String, List<int>> answersByUser;
  final int? compatibilityScore;

  const MatchRecord({
    required this.id,
    required this.user1Id,
    required this.user2Id,
    required this.createdAt,
    required this.chatExpiresAt,
    this.isFateMatch = false,
    this.isLocked = false,
    this.compatibilityStatus = 'pending_ai_test',
    this.aiQuestions = const [],
    this.answersByUser = const {},
    this.compatibilityScore,
  });

  factory MatchRecord.fromJson(Map<String, dynamic> json) {
    final rawAnswers = (json['answers_by_user'] as Map<String, dynamic>?) ?? {};
    final parsedAnswers = rawAnswers.map(
      (k, v) => MapEntry(k, (v as List<dynamic>).map((n) => (n as num).toInt()).toList()),
    );
    final rawQs = (json['ai_questions'] as List<dynamic>?) ?? [];
    return MatchRecord(
      id: json['id'] as String,
      user1Id: json['user1_id'] as String,
      user2Id: json['user2_id'] as String,
      createdAt: json['created_at'] as String,
      chatExpiresAt: json['chat_expires_at'] as String,
      isFateMatch: (json['is_fate_match'] as bool?) ?? false,
      isLocked: (json['is_locked'] as bool?) ?? false,
      compatibilityStatus: (json['compatibility_status'] as String?) ?? 'passed',
      aiQuestions: rawQs
          .map((q) => AIScenarioQuestion.fromJson(Map<String, dynamic>.from(q as Map)))
          .toList(),
      answersByUser: parsedAnswers,
      compatibilityScore: (json['compatibility_score'] as num?)?.toInt(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'user1_id': user1Id,
        'user2_id': user2Id,
        'created_at': createdAt,
        'chat_expires_at': chatExpiresAt,
        'is_fate_match': isFateMatch,
        'is_locked': isLocked,
        'compatibility_status': compatibilityStatus,
        'ai_questions': aiQuestions.map((q) => {
              'id': q.id,
              'scenario': q.scenario,
              'options': q.options,
            }).toList(),
        'answers_by_user': answersByUser,
        'compatibility_score': compatibilityScore,
      };
}

class ChatMessage {
  final String id;
  final String matchId;
  final String senderId;
  final String content;
  final String createdAt;

  const ChatMessage({
    required this.id,
    required this.matchId,
    required this.senderId,
    required this.content,
    required this.createdAt,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
        id: json['id'] as String,
        matchId: json['match_id'] as String,
        senderId: json['sender_id'] as String,
        content: (json['content'] as String?) ?? '',
        createdAt: json['created_at'] as String,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'match_id': matchId,
        'sender_id': senderId,
        'content': content,
        'created_at': createdAt,
      };
}

class MonetizationSummary {
  final bool isFloatPlus;
  final int bubbles;
  final Map<int, bool> rewindsUsedOnDay;
  final Map<int, bool> superFloatedOnDay;
  final Map<int, bool> wildcardPassOnDay;
  final bool isGhostActive;
  final bool isPopShieldActive;
  final List<String> lastLookMatchIds;

  const MonetizationSummary({
    this.isFloatPlus = false,
    this.bubbles = 3,
    this.rewindsUsedOnDay = const {},
    this.superFloatedOnDay = const {},
    this.wildcardPassOnDay = const {},
    this.isGhostActive = false,
    this.isPopShieldActive = false,
    this.lastLookMatchIds = const [],
  });
}

class SimState {
  final int dayNumber;
  final bool isReckoningTime;
  final bool isEarlyBirdHour;

  const SimState({
    this.dayNumber = 1,
    this.isReckoningTime = false,
    this.isEarlyBirdHour = false,
  });

  SimState copyWith({
    int? dayNumber,
    bool? isReckoningTime,
    bool? isEarlyBirdHour,
  }) =>
      SimState(
        dayNumber: dayNumber ?? this.dayNumber,
        isReckoningTime: isReckoningTime ?? this.isReckoningTime,
        isEarlyBirdHour: isEarlyBirdHour ?? this.isEarlyBirdHour,
      );

  factory SimState.fromJson(Map<String, dynamic> json) => SimState(
        dayNumber: (json['dayNumber'] as num?)?.toInt() ?? 1,
        isReckoningTime: (json['isReckoningTime'] as bool?) ?? false,
        isEarlyBirdHour: (json['isEarlyBirdHour'] as bool?) ?? false,
      );

  Map<String, dynamic> toJson() => {
        'dayNumber': dayNumber,
        'isReckoningTime': isReckoningTime,
        'isEarlyBirdHour': isEarlyBirdHour,
      };
}

class PopLogDisplayEntry {
  final String id;
  final Profile popper;
  final String poppedAt;

  const PopLogDisplayEntry({
    required this.id,
    required this.popper,
    required this.poppedAt,
  });
}

import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../data/seed_profiles.dart';
import '../models/float_models.dart';
import '../state/float_controller.dart';
import '../theme/float_theme.dart';
import '../utils/compatibility.dart';
import '../widgets/float_avatar.dart';

class MatchesChatScreen extends StatefulWidget {
  final FloatController controller;

  const MatchesChatScreen({super.key, required this.controller});

  @override
  State<MatchesChatScreen> createState() => _MatchesChatScreenState();
}

class _MatchesChatScreenState extends State<MatchesChatScreen> {
  List<MatchRecord> _matches = [];
  Map<String, Profile> _profilesMap = {};
  List<ChatMessage> _messages = [];
  StreamSubscription<List<ChatMessage>>? _msgSub;
  final _msgCtrl = TextEditingController();
  final Map<int, int> _aiAnswers = {};
  final Map<String, String> _quizAnswers = {};
  PartnerSimulationMode _simMode = PartnerSimulationMode.auto;
  bool _generatingAi = false;
  late Timer _timer;
  DateTime _now = DateTime.now();
  String? _loadedKey;
  String? _subscribedMatchId;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
    _loadMatches();
  }

  @override
  void didUpdateWidget(covariant MatchesChatScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final key =
        '${widget.controller.currentUser?.id}_${widget.controller.backendMode}_${widget.controller.refreshCounter}';
    if (key != _loadedKey) {
      _loadMatches();
    } else {
      _syncActiveMatch();
    }
  }

  @override
  void dispose() {
    _timer.cancel();
    _msgSub?.cancel();
    _msgCtrl.dispose();
    super.dispose();
  }

  MatchRecord? get _activeMatch {
    if (_matches.isEmpty) return null;
    final sel = widget.controller.selectedMatchId;
    return _matches.firstWhere((m) => m.id == sel, orElse: () => _matches.first);
  }

  Future<void> _loadMatches() async {
    final user = widget.controller.currentUser;
    if (user == null) return;
    _loadedKey = '${user.id}_${widget.controller.backendMode}_${widget.controller.refreshCounter}';

    if (widget.controller.backendMode == BackendMode.sandbox) {
      final list = widget.controller.sandbox.getMatchesForUser(user.id);
      final map = widget.controller.sandbox.getProfilesMap();
      if (!mounted) return;
      setState(() {
        _matches = list;
        _profilesMap = map;
      });
      await _syncActiveMatch();
      return;
    }

    try {
      final list = await widget.controller.cloud.getMatchesForUser(user.id);
      final partnerIds =
          list.map((m) => m.user1Id == user.id ? m.user2Id : m.user1Id).toList();
      final map = await widget.controller.cloud.getProfilesMap(partnerIds);
      if (!mounted) return;
      setState(() {
        _matches = list;
        _profilesMap = map;
      });
      await _syncActiveMatch();
    } catch (e) {
      widget.controller.showToast(e.toString());
    }
  }

  Future<void> _syncActiveMatch() async {
    final match = _activeMatch;
    if (match == null) {
      await _msgSub?.cancel();
      _subscribedMatchId = null;
      if (mounted) setState(() => _messages = []);
      return;
    }

    if (widget.controller.backendMode == BackendMode.cloud &&
        match.compatibilityStatus == 'pending_ai_test' &&
        match.aiQuestions.length < 3 &&
        !_generatingAi) {
      _generatingAi = true;
      widget.controller.cloud.generateMatchAIQuestions(match.id).then((_) {
        _generatingAi = false;
        _loadMatches();
      }).catchError((_) {
        _generatingAi = false;
      });
    }

    if (widget.controller.backendMode == BackendMode.sandbox) {
      if (mounted) {
        setState(() {
          _messages = widget.controller.sandbox.getMessages(match.id);
        });
      }
      return;
    }

    if (_subscribedMatchId != match.id) {
      await _msgSub?.cancel();
      _subscribedMatchId = match.id;
      _msgSub = widget.controller.cloud.subscribeMatchMessages(match.id).listen((msgs) {
        if (mounted) setState(() => _messages = msgs);
      });
    }
  }

  Future<void> _submitAITest(MatchRecord match) async {
    if (_aiAnswers.length < 3) return;
    final answers = [0, 1, 2].map((i) => _aiAnswers[i]!).toList();
    final user = widget.controller.currentUser!;

    MatchRecord? updated;
    if (widget.controller.backendMode == BackendMode.sandbox) {
      updated = await widget.controller.sandbox
          .submitCompatibilityAnswers(match.id, user.id, answers, _simMode);
    } else {
      try {
        updated = await widget.controller.cloud.submitCompatibilityAnswers(match.id, answers);
      } catch (e) {
        widget.controller.showToast(e.toString());
        return;
      }
    }

    _aiAnswers.clear();
    await _loadMatches();
    if (updated?.compatibilityStatus == 'passed') {
      widget.controller
          .showToast('🎉 Compatibility Passed (${updated!.compatibilityScore}/3)! Chat unlocked.');
    } else if (updated?.compatibilityStatus == 'failed') {
      widget.controller
          .showToast('💥 Compatibility Failed (${updated!.compatibilityScore}/3). Not a match.');
    } else {
      widget.controller.showToast('Answers saved! Waiting for your match.');
    }
  }

  Future<void> _sendMessage(MatchRecord match) async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty) return;
    _msgCtrl.clear();
    final user = widget.controller.currentUser!;

    if (widget.controller.backendMode == BackendMode.sandbox) {
      await widget.controller.sandbox.sendMessage(match.id, user.id, text);
      await _syncActiveMatch();
      return;
    }

    try {
      await widget.controller.cloud.sendMessage(match.id, user.id, text);
    } catch (e) {
      _msgCtrl.text = text;
      widget.controller.showToast(e.toString());
    }
  }

  Future<void> _openLastLookSheet(MatchRecord match) async {
    var selectedPrompt = lastLookIcebreakers.first;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF0F172A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Last Look (${widget.controller.backendMode == BackendMode.cloud ? 'R19' : '\$0.99'})',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: FloatColors.gold,
                  ),
                ),
                const SizedBox(height: 12),
                ...lastLookIcebreakers.map(
                  (p) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: InkWell(
                      onTap: () => setSheetState(() => selectedPrompt = p),
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: selectedPrompt == p
                              ? FloatColors.gold
                              : Colors.white.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          '“$p”',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: selectedPrompt == p ? FontWeight.w800 : FontWeight.w500,
                            color: selectedPrompt == p ? const Color(0xFF07090F) : Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: FloatColors.crimsonPop,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () async {
                    Navigator.of(ctx).pop();
                    if (widget.controller.backendMode == BackendMode.sandbox) {
                      await widget.controller.sandbox.simulatePurchaseLastLook(
                        widget.controller.currentUser!.id,
                        match.id,
                        selectedPrompt,
                      );
                      await widget.controller.refreshStats();
                      await _syncActiveMatch();
                      widget.controller.showToast('Last Look icebreaker sent!');
                    } else {
                      try {
                        await widget.controller.launchPaystackCheckout(
                          productKey: 'last_look',
                          matchId: match.id,
                          icebreakerText: selectedPrompt,
                        );
                      } catch (e) {
                        widget.controller.showToast(e.toString());
                      }
                    }
                  },
                  child: Text(
                    widget.controller.backendMode == BackendMode.cloud
                        ? 'PAY R19 VIA PAYSTACK & SEND'
                        : 'SIMULATE PURCHASE & SEND',
                    style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.controller.currentUser!;
    final match = _activeMatch;

    if (match == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 24, 18, 110),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: Container(
              padding: const EdgeInsets.all(28),
              decoration: FloatTheme.cardDecoration(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Icon(Icons.chat_bubble_outline, color: FloatColors.gold, size: 28),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'No Mutual Floats Yet',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Leave balloons floating during the day, then jump to the 8:00 PM Reckoning to accept mutual floats and take the 3-Question AI Compatibility Check.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13.5, color: FloatColors.mutedText),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final partnerId = match.user1Id == user.id ? match.user2Id : match.user1Id;
    final partner = _profilesMap[partnerId];
    final expires = DateTime.tryParse(match.chatExpiresAt) ?? _now;
    final remainingMs = expires.difference(_now).inMilliseconds;
    final isLocked = match.isLocked || remainingMs <= 0;
    final hasLastLook = widget.controller.monetization.lastLookMatchIds.contains(match.id);
    final myAlreadySubmitted = match.answersByUser.containsKey(user.id);

    return Column(
      children: [
        // Horizontal Match Switcher Strip
        SizedBox(
          height: 80,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            itemCount: _matches.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, idx) {
              final m = _matches[idx];
              final pId = m.user1Id == user.id ? m.user2Id : m.user1Id;
              final p = _profilesMap[pId];
              final selected = m.id == match.id;
              return GestureDetector(
                onTap: () {
                  widget.controller.selectMatch(m.id);
                  _syncActiveMatch();
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: selected
                        ? FloatColors.gold.withValues(alpha: 0.16)
                        : Colors.white.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: selected
                          ? FloatColors.gold.withValues(alpha: 0.6)
                          : Colors.white.withValues(alpha: 0.1),
                    ),
                  ),
                  child: Row(
                    children: [
                      FloatAvatar(
                        imageUrl: p?.avatarUrl ?? '',
                        name: p?.displayName ?? 'Match',
                        size: 40,
                      ),
                      const SizedBox(width: 10),
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p?.displayName ?? 'Match',
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                          ),
                          Text(
                            m.compatibilityStatus == 'pending_ai_test'
                                ? 'AI Test Needed'
                                : (m.compatibilityStatus == 'failed'
                                    ? 'Incompatible'
                                    : 'Chat Open'),
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: m.compatibilityStatus == 'passed'
                                  ? FloatColors.emeraldSoft
                                  : (m.compatibilityStatus == 'failed'
                                      ? FloatColors.coralSoft
                                      : FloatColors.gold),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),

        // Active Match Panel
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 98),
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: FloatTheme.cardDecoration(),
              child: Column(
                children: [
                  // Match Header
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.03),
                      border: Border(
                          bottom: BorderSide(color: Colors.white.withValues(alpha: 0.08))),
                    ),
                    child: Row(
                      children: [
                        FloatAvatar(
                          imageUrl: partner?.avatarUrl ?? '',
                          name: partner?.displayName ?? 'Match',
                          size: 38,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${partner?.displayName ?? 'Match'}, ${partner?.age ?? ''}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800, fontSize: 15),
                              ),
                              Text(
                                partner?.city ?? '',
                                style: const TextStyle(
                                    fontSize: 11.5, color: FloatColors.mutedText),
                              ),
                            ],
                          ),
                        ),
                        if (match.compatibilityStatus == 'passed') ...[
                          Container(
                            padding:
                                const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: isLocked
                                  ? FloatColors.crimsonPop.withValues(alpha: 0.2)
                                  : Colors.white.withValues(alpha: 0.07),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              isLocked ? '🔒 EXPIRED' : '⏱ ${formatDurationMs(remainingMs)}',
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: isLocked
                                    ? FloatColors.coralSoft
                                    : FloatColors.champagne,
                              ),
                            ),
                          ),
                          if (!isLocked && !hasLastLook)
                            IconButton(
                              tooltip: 'Last Look Icebreaker',
                              onPressed: () => _openLastLookSheet(match),
                              icon: const Icon(Icons.auto_awesome,
                                  size: 18, color: FloatColors.gold),
                            ),
                          if (widget.controller.backendMode == BackendMode.sandbox && !isLocked)
                            IconButton(
                              tooltip: 'Simulate 72h Expiry',
                              onPressed: () async {
                                await widget.controller.sandbox.expireMatchChat(match.id);
                                await _loadMatches();
                              },
                              icon: const Icon(Icons.lock_clock,
                                  size: 18, color: FloatColors.mutedText),
                            ),
                        ],
                      ],
                    ),
                  ),

                  // Body by Compatibility Status
                  Expanded(
                    child: _buildMatchBody(
                      user,
                      partner,
                      match,
                      isLocked,
                      myAlreadySubmitted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMatchBody(
    Profile user,
    Profile? partner,
    MatchRecord match,
    bool isLocked,
    bool myAlreadySubmitted,
  ) {
    if (match.compatibilityStatus == 'pending_ai_test') {
      if (widget.controller.backendMode == BackendMode.cloud && myAlreadySubmitted) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.hourglass_top, color: FloatColors.gold, size: 36),
                const SizedBox(height: 10),
                const Text('Answers Submitted!',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(
                  'Waiting for ${partner?.displayName ?? 'your match'} to finish their 3 scenarios.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: FloatColors.mutedText, fontSize: 13),
                ),
              ],
            ),
          ),
        );
      }

      if (match.aiQuestions.length < 3) {
        return const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: FloatColors.gold),
              SizedBox(height: 12),
              Text(
                'AI GENERATING 3 SCENARIOS...',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: FloatColors.gold),
              ),
            ],
          ),
        );
      }

      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: FloatColors.gold.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: FloatColors.gold.withValues(alpha: 0.3)),
            ),
            child: Text(
              'AI Compatibility Gate: Match at least 2 of 3 scenarios with ${partner?.displayName ?? 'your match'} to unlock chat.',
              style: const TextStyle(fontSize: 12.5, color: FloatColors.champagne),
            ),
          ),
          const SizedBox(height: 14),
          ...List.generate(match.aiQuestions.length, (qIdx) {
            final q = match.aiQuestions[qIdx];
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Scenario ${qIdx + 1}: ${q.scenario}',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  ...List.generate(q.options.length, (optIdx) {
                    final chosen = _aiAnswers[qIdx] == optIdx;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: InkWell(
                        onTap: () => setState(() => _aiAnswers[qIdx] = optIdx),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                          decoration: BoxDecoration(
                            color: chosen
                                ? FloatColors.gold
                                : Colors.white.withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: chosen
                                  ? FloatColors.gold
                                  : Colors.white.withValues(alpha: 0.1),
                            ),
                          ),
                          child: Text(
                            q.options[optIdx],
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: chosen ? FontWeight.w800 : FontWeight.w500,
                              color: chosen ? const Color(0xFF07090F) : Colors.white,
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ],
              ),
            );
          }),
          if (widget.controller.backendMode == BackendMode.sandbox) ...[
            Wrap(
              spacing: 6,
              children: [
                (PartnerSimulationMode.auto, 'Realistic AI'),
                (PartnerSimulationMode.pass, 'Force Pass (3/3)'),
                (PartnerSimulationMode.fail, 'Force Fail (0/3)'),
              ].map((m) {
                final active = _simMode == m.$1;
                return ChoiceChip(
                  label: Text(m.$2, style: const TextStyle(fontSize: 11)),
                  selected: active,
                  onSelected: (_) => setState(() => _simMode = m.$1),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
          ],
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: FloatColors.crimsonPop,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 15),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: _aiAnswers.length == 3 ? () => _submitAITest(match) : null,
            child: const Text(
              'SUBMIT ANSWERS & GRADE COMPATIBILITY',
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, letterSpacing: 1),
            ),
          ),
        ],
      );
    }

    if (match.compatibilityStatus == 'failed') {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              const Text('💥', style: TextStyle(fontSize: 38)),
              const SizedBox(height: 8),
              Text(
                'Not Compatible (${match.compatibilityScore ?? 0}/3 Aligned)',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 6),
              const Text(
                'Chat remains sealed so you only invest energy in real alignment.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: FloatColors.mutedText),
              ),
              if (widget.controller.backendMode == BackendMode.sandbox) ...[
                const SizedBox(height: 16),
                OutlinedButton(
                  onPressed: () async {
                    await widget.controller.sandbox
                        .retryCompatibilityTest(match.id, user, partner);
                    await _loadMatches();
                  },
                  child: const Text('Sandbox: Retry with 3 New AI Scenarios'),
                ),
              ],
            ],
          ),
        ),
      );
    }

    if (isLocked) {
      final allAnswered = unlockQuizQuestions.every((q) => _quizAnswers.containsKey(q.id));
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: FloatColors.crimsonPop.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: FloatColors.crimsonPop.withValues(alpha: 0.35)),
            ),
            child: const Text(
              '🔒 72-Hour Chat Window Expired — Complete this 3-question quiz to unlock for +72 hours.',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 14),
          ...unlockQuizQuestions.map(
            (q) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(q.question,
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                  const SizedBox(height: 6),
                  ...q.options.map((opt) {
                    final chosen = _quizAnswers[q.id] == opt;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: InkWell(
                        onTap: () => setState(() => _quizAnswers[q.id] = opt),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(11),
                          decoration: BoxDecoration(
                            color: chosen
                                ? FloatColors.gold
                                : Colors.white.withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            opt,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: chosen ? const Color(0xFF07090F) : Colors.white,
                              fontWeight: chosen ? FontWeight.w800 : FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: FloatColors.crimsonPop,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: allAnswered
                ? () async {
                    final summary = _quizAnswers.values.join(' • ');
                    if (widget.controller.backendMode == BackendMode.sandbox) {
                      await widget.controller.sandbox
                          .unlockMatchChat(match.id, user.id, summary);
                    } else {
                      await widget.controller.cloud.unlockMatchChat(match.id, summary);
                    }
                    _quizAnswers.clear();
                    await _loadMatches();
                  }
                : null,
            icon: const Icon(Icons.lock_open, size: 16),
            label: const Text('UNLOCK MATCH CHAT (+72H)',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12)),
          ),
        ],
      );
    }

    // Active Chat Messages + Input
    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(14),
            itemCount: _messages.length,
            itemBuilder: (context, idx) {
              final m = _messages[idx];
              final isMine = m.senderId == user.id;
              return Align(
                alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  constraints: const BoxConstraints(maxWidth: 280),
                  decoration: BoxDecoration(
                    gradient: isMine
                        ? const LinearGradient(colors: [FloatColors.gold, FloatColors.amber])
                        : null,
                    color: isMine ? null : Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Text(
                    m.content,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: isMine ? FontWeight.w600 : FontWeight.w400,
                      color: isMine ? const Color(0xFF07090F) : Colors.white,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.03),
            border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.08))),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _msgCtrl,
                  onSubmitted: (_) => _sendMessage(match),
                  decoration: InputDecoration(
                    hintText: 'Message ${partner?.displayName ?? ''}...',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                style: IconButton.styleFrom(
                  backgroundColor: FloatColors.crimsonPop,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.all(13),
                ),
                onPressed: () => _sendMessage(match),
                icon: const Icon(Icons.send, size: 18),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

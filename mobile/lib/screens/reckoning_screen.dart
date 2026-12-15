import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../models/float_models.dart';
import '../state/float_controller.dart';
import '../theme/float_theme.dart';
import '../utils/compatibility.dart';

class ReckoningScreen extends StatefulWidget {
  final FloatController controller;

  const ReckoningScreen({super.key, required this.controller});

  @override
  State<ReckoningScreen> createState() => _ReckoningScreenState();
}

class _ReckoningScreenState extends State<ReckoningScreen> {
  List<ReckoningItem> _queue = [];
  Map<String, Profile> _profilesMap = {};
  late Timer _clockTimer;
  DateTime _now = DateTime.now();
  String? _loadedKey;

  @override
  void initState() {
    super.initState();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
    _loadQueue();
  }

  @override
  void didUpdateWidget(covariant ReckoningScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final key =
        '${widget.controller.currentUser?.id}_${widget.controller.backendMode}_${widget.controller.refreshCounter}';
    if (key != _loadedKey) _loadQueue();
  }

  @override
  void dispose() {
    _clockTimer.cancel();
    super.dispose();
  }

  Future<void> _loadQueue() async {
    final user = widget.controller.currentUser;
    if (user == null) return;
    _loadedKey = '${user.id}_${widget.controller.backendMode}_${widget.controller.refreshCounter}';

    if (widget.controller.backendMode == BackendMode.sandbox) {
      if (!mounted) return;
      setState(() {
        _queue = widget.controller.sandbox.getReckoningQueue(user.id);
        _profilesMap = widget.controller.sandbox.getProfilesMap();
      });
      return;
    }

    try {
      final items = await widget.controller.cloud.getReckoningQueue(user.id);
      final map =
          await widget.controller.cloud.getProfilesMap(items.map((e) => e.suitorId).toList());
      if (!mounted) return;
      setState(() {
        _queue = items;
        _profilesMap = map;
      });
    } catch (e) {
      widget.controller.showToast(e.toString());
    }
  }

  Future<void> _resolve(ReckoningItem item, String decision) async {
    MatchRecord? created;
    if (widget.controller.backendMode == BackendMode.sandbox) {
      created = await widget.controller.sandbox.resolveReckoningItem(item.id, decision);
    } else {
      try {
        created = await widget.controller.cloud.resolveReckoningItem(item.id, decision);
      } catch (e) {
        widget.controller.showToast(e.toString());
        return;
      }
    }

    await widget.controller.refreshStats();
    await _loadQueue();
    if (created != null) {
      widget.controller.selectMatch(created.id);
      widget.controller.setTab(AppTab.chats);
      widget.controller.showToast('Mutual Float! 72-hour chat window opened.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final sim = widget.controller.simState;
    final pending = _queue.where((q) => q.status == 'pending').toList();
    final resolved = _queue.where((q) => q.status != 'pending').toList();

    if (!sim.isReckoningTime && _queue.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 24, 18, 110),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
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
                      color: FloatColors.gold.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: FloatColors.gold.withValues(alpha: 0.3)),
                    ),
                    child: const Icon(Icons.notifications_none, color: FloatColors.gold, size: 28),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    '8:00 PM RECKONING LOCKED',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 2.2,
                      color: FloatColors.gold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'The Reckoning Happens at 8:00 PM',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Finish reviewing today’s 10 balloons, then advance to 8:00 PM to see who didn’t pop you.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13.5, color: FloatColors.mutedText),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: FloatColors.crimsonPop,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 15),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: () => widget.controller
                        .triggerReckoning(earlyBird: widget.controller.monetization.isFloatPlus),
                    child: const Text(
                      'RUN 8:00 PM RECKONING NOW',
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, letterSpacing: 1),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 110),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: FloatTheme.cardDecoration(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '8:00 PM RECKONING • DAY ${sim.dayNumber}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 2,
                        color: FloatColors.gold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${pending.length} Survivor${pending.length == 1 ? '' : 's'} Left You Floating',
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'You have 24 hours to POP or ACCEPT each survivor before their balloon drifts away.',
                      style: TextStyle(fontSize: 12.5, color: FloatColors.mutedText),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              if (pending.isEmpty)
                Container(
                  padding: const EdgeInsets.all(26),
                  decoration: FloatTheme.cardDecoration(),
                  child: const Column(
                    children: [
                      Text(
                        'No Pending Survivors Right Now',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Check your Chats tab to message everyone you accepted, or start a new day for 10 fresh picks.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13, color: FloatColors.mutedText),
                      ),
                    ],
                  ),
                )
              else
                ...pending.map((item) {
                  final suitor = _profilesMap[item.suitorId];
                  if (suitor == null) return const SizedBox.shrink();
                  final expires = DateTime.tryParse(item.expiresAt) ?? _now;
                  final remainingMs = expires.difference(_now).inMilliseconds;

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Container(
                      clipBehavior: Clip.antiAlias,
                      decoration: FloatTheme.cardDecoration(),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                            color: FloatColors.gold.withValues(alpha: 0.1),
                            child: Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  '🔔 "${item.notificationText}"',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFFFDE68A),
                                  ),
                                ),
                                Text(
                                  '⏱ 24h Window: ${formatDurationMs(remainingMs)}',
                                  style: const TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(16),
                                      child: Image.network(
                                        suitor.avatarUrl,
                                        width: 96,
                                        height: 96,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, _, _) => Container(
                                          width: 96,
                                          height: 96,
                                          color: const Color(0xFF1E293B),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${suitor.displayName}, ${suitor.age}',
                                            style: const TextStyle(
                                              fontSize: 19,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                          Text(
                                            '${suitor.gender} • ${suitor.sexuality} • ${suitor.city}',
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              color: FloatColors.mutedText,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Wrap(
                                            spacing: 6,
                                            runSpacing: 6,
                                            children: [
                                              Container(
                                                padding: const EdgeInsets.symmetric(
                                                    horizontal: 8, vertical: 3),
                                                decoration: BoxDecoration(
                                                  color: FloatColors.crimsonPop
                                                      .withValues(alpha: 0.16),
                                                  borderRadius: BorderRadius.circular(999),
                                                ),
                                                child: Text(
                                                  '💥 ${suitor.isGhost ? '?' : suitor.poppedCount} Popped',
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w800,
                                                    color: FloatColors.coralSoft,
                                                  ),
                                                ),
                                              ),
                                              if (item.isFateMatch)
                                                Container(
                                                  padding: const EdgeInsets.symmetric(
                                                      horizontal: 8, vertical: 3),
                                                  decoration: BoxDecoration(
                                                    color: FloatColors.gold,
                                                    borderRadius: BorderRadius.circular(999),
                                                  ),
                                                  child: const Text(
                                                    '✨ WILDCARD FATE',
                                                    style: TextStyle(
                                                      fontSize: 10,
                                                      fontWeight: FontWeight.w900,
                                                      color: Color(0xFF07090F),
                                                    ),
                                                  ),
                                                )
                                              else if (item.isMutualFloat)
                                                Container(
                                                  padding: const EdgeInsets.symmetric(
                                                      horizontal: 8, vertical: 3),
                                                  decoration: BoxDecoration(
                                                    color: FloatColors.emeraldFloat
                                                        .withValues(alpha: 0.2),
                                                    borderRadius: BorderRadius.circular(999),
                                                  ),
                                                  child: const Text(
                                                    'YOU FLOATED TOO',
                                                    style: TextStyle(
                                                      fontSize: 10,
                                                      fontWeight: FontWeight.w900,
                                                      color: FloatColors.emeraldSoft,
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  '“${suitor.bio}”',
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    height: 1.45,
                                    color: Color(0xFFCBD5E1),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: suitor.tags
                                      .map(
                                        (t) => Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 10, vertical: 5),
                                          decoration: BoxDecoration(
                                            color: Colors.white.withValues(alpha: 0.06),
                                            borderRadius: BorderRadius.circular(999),
                                          ),
                                          child: Text(
                                            t,
                                            style: const TextStyle(fontSize: 11),
                                          ),
                                        ),
                                      )
                                      .toList(),
                                ),
                                const SizedBox(height: 14),
                                Row(
                                  children: [
                                    Expanded(
                                      child: ElevatedButton.icon(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: FloatColors.crimsonPop,
                                          foregroundColor: Colors.white,
                                          padding: const EdgeInsets.symmetric(vertical: 13),
                                          shape: RoundedRectangleBorder(
                                              borderRadius: BorderRadius.circular(14)),
                                        ),
                                        onPressed: () => _resolve(item, 'pop'),
                                        icon: const Icon(Icons.close, size: 16),
                                        label: const Text('POP',
                                            style: TextStyle(fontWeight: FontWeight.w900)),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        style: OutlinedButton.styleFrom(
                                          backgroundColor:
                                              FloatColors.emeraldFloat.withValues(alpha: 0.16),
                                          foregroundColor: FloatColors.emeraldSoft,
                                          side: BorderSide(
                                              color: FloatColors.emeraldFloat
                                                  .withValues(alpha: 0.5)),
                                          padding: const EdgeInsets.symmetric(vertical: 13),
                                          shape: RoundedRectangleBorder(
                                              borderRadius: BorderRadius.circular(14)),
                                        ),
                                        onPressed: () => _resolve(item, 'accept'),
                                        icon: const Icon(Icons.favorite, size: 16),
                                        label: const Text('ACCEPT & MATCH',
                                            style: TextStyle(fontWeight: FontWeight.w900)),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),

              if (resolved.isNotEmpty)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: FloatTheme.cardDecoration(radius: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'SETTLED IN THIS RECKONING',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: FloatColors.mutedText,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...resolved.map((item) {
                        final s = _profilesMap[item.suitorId];
                        final accepted = item.status == 'accepted';
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(s?.displayName ?? 'Member',
                                  style: const TextStyle(fontWeight: FontWeight.w700)),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 3),
                                decoration: BoxDecoration(
                                  color: (accepted
                                          ? FloatColors.emeraldFloat
                                          : FloatColors.crimsonPop)
                                      .withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  accepted ? 'MATCHED' : 'POPPED',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w900,
                                    color: accepted
                                        ? FloatColors.emeraldSoft
                                        : FloatColors.coralSoft,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

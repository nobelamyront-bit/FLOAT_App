import 'dart:math';
import 'package:material_ui/material_ui.dart';
import '../models/float_models.dart';
import '../state/float_controller.dart';
import '../theme/float_theme.dart';
import '../widgets/balloon_card.dart';
import '../widgets/countdown_clock.dart';

class DiscoverScreen extends StatefulWidget {
  final FloatController controller;

  const DiscoverScreen({super.key, required this.controller});

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  List<DailyPick> _picks = [];
  Map<String, Profile> _profilesMap = {};
  int _activeIndex = 0;
  bool _loading = false;
  String? _loadedKey;

  @override
  void initState() {
    super.initState();
    _loadPicks();
  }

  @override
  void didUpdateWidget(covariant DiscoverScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final user = widget.controller.currentUser;
    final key = '${user?.id}_${widget.controller.backendMode}_${widget.controller.simState.dayNumber}_${widget.controller.refreshCounter}';
    if (key != _loadedKey) {
      _loadPicks();
    }
  }

  Future<void> _loadPicks() async {
    final user = widget.controller.currentUser;
    if (user == null) return;
    final dayNumber = widget.controller.simState.dayNumber;
    _loadedKey = '${user.id}_${widget.controller.backendMode}_${dayNumber}_${widget.controller.refreshCounter}';

    if (widget.controller.backendMode == BackendMode.sandbox) {
      final daily = await widget.controller.sandbox.getDailyPicks(user.id, dayNumber);
      final map = widget.controller.sandbox.getProfilesMap();
      final firstUndecided = daily.indexWhere((p) => !p.isPopped && !p.isSaved);
      if (!mounted) return;
      setState(() {
        _picks = daily;
        _profilesMap = map;
        _activeIndex = firstUndecided == -1 ? daily.length : firstUndecided;
      });
      return;
    }

    setState(() => _loading = true);
    try {
      final daily = await widget.controller.cloud.getDailyPicks(dayNumber);
      final map = await widget.controller.cloud
          .getProfilesMap(daily.map((p) => p.suggestedUserId).toList());
      final firstUndecided = daily.indexWhere((p) => !p.isPopped && !p.isSaved);
      if (!mounted) return;
      setState(() {
        _picks = daily;
        _profilesMap = map;
        _activeIndex = firstUndecided == -1 ? daily.length : firstUndecided;
      });
    } catch (e) {
      widget.controller.showToast(e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _handleDecision(DailyPick currentPick, String decision) async {
    if (widget.controller.backendMode == BackendMode.sandbox) {
      await widget.controller.sandbox.saveDecision(currentPick.id, decision);
      final refreshed = await widget.controller.sandbox
          .getDailyPicks(widget.controller.currentUser!.id, widget.controller.simState.dayNumber);
      if (!mounted) return;
      setState(() {
        _picks = refreshed;
        _activeIndex = _activeIndex + 1 < refreshed.length ? _activeIndex + 1 : refreshed.length;
      });
      await widget.controller.refreshStats();
      return;
    }

    try {
      final updated = await widget.controller.cloud.saveDecision(currentPick.id, decision);
      final next = _picks.map((p) => p.id == updated.id ? updated : p).toList();
      if (!mounted) return;
      setState(() {
        _picks = next;
        _activeIndex = _activeIndex + 1 < next.length ? _activeIndex + 1 : next.length;
      });
      await widget.controller.refreshStats();
    } catch (e) {
      widget.controller.showToast(e.toString());
    }
  }

  Future<void> _handleRewind() async {
    final user = widget.controller.currentUser!;
    final day = widget.controller.simState.dayNumber;

    if (widget.controller.backendMode == BackendMode.sandbox) {
      final err = await widget.controller.sandbox.rewindLastPop(user.id, day);
      if (err != null) {
        widget.controller.showToast(err);
      } else {
        widget.controller.showToast('🎈 Balloon re-inflated! Daily FLOAT+ Rewind used.');
        await widget.controller.refreshStats();
        await _loadPicks();
      }
      return;
    }

    try {
      await widget.controller.cloud.rewindLastPop(day);
      widget.controller.showToast('🎈 Balloon re-inflated! Daily FLOAT+ Rewind used.');
      await widget.controller.refreshStats();
      await _loadPicks();
    } catch (e) {
      widget.controller.showToast(e.toString());
    }
  }

  Future<void> _handleReportBlock(DailyPick currentPick, String targetUserId) async {
    if (widget.controller.backendMode == BackendMode.cloud) {
      try {
        await widget.controller.cloud
            .reportAndBlockUser(targetUserId, 'Reported from Discover card');
        widget.controller.showToast('User reported and blocked.');
        await _loadPicks();
      } catch (e) {
        widget.controller.showToast(e.toString());
      }
    } else {
      await _handleDecision(currentPick, 'pop');
      widget.controller.showToast('User hidden & reported in sandbox.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.controller.currentUser!;
    final sim = widget.controller.simState;
    final mon = widget.controller.monetization;

    final decidedCount = _picks.where((p) => p.isPopped || p.isSaved).length;
    final poppedToday = _picks.where((p) => p.isPopped).length;
    final floatedToday = _picks.where((p) => p.isSaved).length;
    final allDecided = _picks.isNotEmpty && decidedCount == _picks.length;
    final currentPick =
        (!allDecided && _activeIndex < _picks.length) ? _picks[_activeIndex] : null;
    final candidate =
        currentPick != null ? _profilesMap[currentPick.suggestedUserId] : null;

    final canRewind = mon.isFloatPlus &&
        poppedToday > 0 &&
        !(mon.rewindsUsedOnDay[sim.dayNumber] ?? false);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: Column(
            children: [
              CountdownClock(
                backendMode: widget.controller.backendMode,
                isReckoningTime: sim.isReckoningTime,
                isEarlyBirdHour: sim.isEarlyBirdHour,
                isFloatPlus: mon.isFloatPlus,
                onAdvanceTo8PM: () => widget.controller.triggerReckoning(earlyBird: false),
                onAdvanceTo6PM: () => widget.controller.triggerReckoning(earlyBird: true),
                onOpenReckoning: () => widget.controller.setTab(AppTab.matches),
              ),
              const SizedBox(height: 14),

              // Progress Strip + Rewind
              Row(
                children: [
                  Expanded(
                    child: Row(
                      children: List.generate(max(10, _picks.length), (idx) {
                        final p = idx < _picks.length ? _picks[idx] : null;
                        var color = Colors.white.withValues(alpha: 0.14);
                        if (p != null) {
                          if (p.isPopped) {
                            color = FloatColors.crimsonPop;
                          } else if (p.isSaved) {
                            color = FloatColors.emeraldFloat;
                          } else if (idx == _activeIndex) {
                            color = FloatColors.gold;
                          } else if (p.isWildcard) {
                            color = FloatColors.gold.withValues(alpha: 0.45);
                          }
                        }
                        return Expanded(
                          child: GestureDetector(
                            onTap: p != null ? () => setState(() => _activeIndex = idx) : null,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              height: 6,
                              margin: const EdgeInsets.symmetric(horizontal: 2),
                              decoration: BoxDecoration(
                                color: color,
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                  if (mon.isFloatPlus) ...[
                    const SizedBox(width: 10),
                    InkWell(
                      onTap: canRewind ? _handleRewind : null,
                      borderRadius: BorderRadius.circular(999),
                      child: Opacity(
                        opacity: canRewind ? 1 : 0.35,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.replay, size: 12, color: FloatColors.champagne),
                              const SizedBox(width: 4),
                              Text(
                                (mon.rewindsUsedOnDay[sim.dayNumber] ?? false)
                                    ? 'USED'
                                    : 'REWIND',
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: FloatColors.champagne,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ] else if (poppedToday > 0) ...[
                    const SizedBox(width: 10),
                    InkWell(
                      onTap: () => widget.controller.setTab(AppTab.explore),
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: FloatColors.gold.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: FloatColors.gold.withValues(alpha: 0.35)),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.replay, size: 12, color: FloatColors.gold),
                            SizedBox(width: 4),
                            Text(
                              'REWIND',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: FloatColors.gold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 16),

              if (_loading)
                Container(
                  padding: const EdgeInsets.all(42),
                  decoration: FloatTheme.cardDecoration(),
                  child: const Column(
                    children: [
                      CircularProgressIndicator(color: FloatColors.gold),
                      SizedBox(height: 14),
                      Text(
                        'LOADING TODAY’S BALLOONS...',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 2,
                          color: FloatColors.mutedText,
                        ),
                      ),
                    ],
                  ),
                )
              else if (!allDecided && candidate != null && currentPick != null)
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 280),
                  child: BalloonCard(
                    key: ValueKey(candidate.id),
                    viewer: user,
                    profile: candidate,
                    pick: currentPick,
                    pickIndex: _activeIndex,
                    totalPicks: _picks.length,
                    onDecide: (d) => _handleDecision(currentPick, d),
                    onReportBlock: (id) => _handleReportBlock(currentPick, id),
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.all(28),
                  decoration: FloatTheme.cardDecoration(),
                  child: Column(
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: FloatColors.emeraldFloat.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                              color: FloatColors.emeraldFloat.withValues(alpha: 0.35)),
                        ),
                        child: const Icon(Icons.check_circle_outline,
                            size: 32, color: FloatColors.emeraldSoft),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _picks.isEmpty
                            ? 'No New Balloons in Pool Yet'
                            : 'All ${_picks.length} Balloons Decided',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _picks.isEmpty
                            ? 'Invite more members or wait for today’s pool refresh.'
                            : 'You popped $poppedToday and left $floatedToday floating for Day ${sim.dayNumber}.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 13.5, color: FloatColors.mutedText),
                      ),
                      const SizedBox(height: 20),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        alignment: WrapAlignment.center,
                        children: [
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: FloatColors.crimsonPop,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 18, vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            onPressed: () => widget.controller
                                .triggerReckoning(earlyBird: mon.isFloatPlus),
                            child: Text(
                              mon.isFloatPlus
                                  ? 'RUN 6:00 PM RECKONING'
                                  : 'RUN 8:00 PM RECKONING',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1,
                              ),
                            ),
                          ),
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: BorderSide(
                                  color: Colors.white.withValues(alpha: 0.14)),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 18, vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            onPressed: widget.controller.advanceNewDay,
                            child: const Text(
                              'NEXT DAY (10 PICKS)',
                              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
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
      ),
    );
  }
}

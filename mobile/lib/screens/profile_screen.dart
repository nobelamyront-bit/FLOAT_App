import 'package:material_ui/material_ui.dart';
import '../models/float_models.dart';
import '../state/float_controller.dart';
import '../theme/float_theme.dart';
import '../widgets/float_avatar.dart';

class ProfileScreen extends StatefulWidget {
  final FloatController controller;

  const ProfileScreen({super.key, required this.controller});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  List<PopLogDisplayEntry> _popLog = [];
  String? _loadedKey;

  @override
  void initState() {
    super.initState();
    _loadPopLog();
  }

  @override
  void didUpdateWidget(covariant ProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final key =
        '${widget.controller.currentUser?.id}_${widget.controller.monetization.isFloatPlus}_${widget.controller.refreshCounter}';
    if (key != _loadedKey) _loadPopLog();
  }

  Future<void> _loadPopLog() async {
    final user = widget.controller.currentUser;
    if (user == null) return;
    _loadedKey =
        '${user.id}_${widget.controller.monetization.isFloatPlus}_${widget.controller.refreshCounter}';

    if (widget.controller.backendMode == BackendMode.sandbox) {
      if (!mounted) return;
      setState(() {
        _popLog = widget.controller.sandbox.getWhoPoppedMe(user.id);
      });
      return;
    }

    if (!widget.controller.monetization.isFloatPlus) {
      if (mounted) setState(() => _popLog = []);
      return;
    }

    final list = await widget.controller.cloud.getWhoPoppedMe(user.id);
    if (mounted) setState(() => _popLog = list);
  }

  Future<void> _toggleGhost() async {
    if (!widget.controller.monetization.isFloatPlus) {
      widget.controller.showToast('Ghost Float requires FLOAT+ subscription.');
      return;
    }
    if (widget.controller.backendMode == BackendMode.sandbox) {
      final active = await widget.controller.sandbox
          .toggleGhostFloat(widget.controller.currentUser!.id);
      await widget.controller.refreshStats();
      widget.controller.showToast(
        active
            ? '👻 Ghost Float ON: Popped Count masked as "?"'
            : 'Ghost Float OFF: Popped Count visible again.',
      );
      return;
    }

    try {
      await widget.controller.cloud.toggleGhostFloat();
      await widget.controller.refreshStats();
      widget.controller.showToast('Ghost Float privacy updated.');
    } catch (e) {
      widget.controller.showToast(e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.controller.currentUser!;
    final mon = widget.controller.monetization;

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
                    Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(18),
                          child: Image.network(
                            user.avatarUrl,
                            width: 68,
                            height: 68,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Container(
                              width: 68,
                              height: 68,
                              color: const Color(0xFF1E293B),
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 8,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    '${user.displayName}, ${user.age}',
                                    style: const TextStyle(
                                        fontSize: 20, fontWeight: FontWeight.w900),
                                  ),
                                  if (user.verificationStatus == 'verified')
                                    const CircleAvatar(
                                      radius: 10,
                                      backgroundColor: Colors.lightBlue,
                                      child: Icon(Icons.check, size: 13, color: Colors.white),
                                    ),
                                  if (mon.isFloatPlus)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: FloatColors.gold,
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                      child: const Text(
                                        'FLOAT+',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w900,
                                          color: Color(0xFF07090F),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              Text(
                                '${user.gender} • ${user.sexuality} • ${user.city}',
                                style: const TextStyle(
                                    fontSize: 12, color: FloatColors.mutedText),
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 12,
                                children: [
                                  Text(
                                    '💥 Popped: ${user.isGhost ? '? (${user.poppedCount})' : user.poppedCount}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: FloatColors.coralSoft,
                                    ),
                                  ),
                                  Text(
                                    '🫧 ${mon.bubbles} Bubbles',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: FloatColors.gold,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: widget.controller.openEditProfile,
                            child: const Text('Edit Bio & Tags'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: FloatColors.coralSoft,
                            side: BorderSide(
                                color: FloatColors.crimsonPop.withValues(alpha: 0.4)),
                          ),
                          onPressed: widget.controller.signOut,
                          icon: const Icon(Icons.logout, size: 16),
                          label: const Text('Sign Out'),
                        ),
                      ],
                    ),
                    const Divider(height: 28, color: Color(0x14FFFFFF)),
                    Text(
                      user.bio,
                      style: const TextStyle(
                          fontSize: 13.5, height: 1.5, color: Color(0xFFCBD5E1)),
                    ),
                    const SizedBox(height: 12),
                    if (user.photoUrls.isNotEmpty) ...[
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: user.photoUrls.take(5).length,
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 5,
                          crossAxisSpacing: 6,
                          mainAxisSpacing: 6,
                          childAspectRatio: 0.8,
                        ),
                        itemBuilder: (context, index) => ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.network(
                            user.photoUrls[index],
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Container(
                              color: const Color(0xFF1E293B),
                              child: const Icon(Icons.person_outline),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: user.tags
                          .map(
                            (t) => Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.06),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(t, style: const TextStyle(fontSize: 12)),
                            ),
                          )
                          .toList(),
                    ),
                    if (mon.isFloatPlus) ...[
                      const Divider(height: 28, color: Color(0x14FFFFFF)),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Expanded(
                            child: Text(
                              '👻 Ghost Float Privacy (mask Popped Count as "?")',
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                            ),
                          ),
                          Switch(
                            value: mon.isGhostActive,
                            activeThumbColor: FloatColors.emeraldFloat,
                            onChanged: (_) => _toggleGhost(),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Secret Log: Who Popped You
              Container(
                padding: const EdgeInsets.all(20),
                decoration: FloatTheme.cardDecoration(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          '👁️ Secret Log: Who Popped You',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
                        ),
                        Container(
                          padding:
                              const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.07),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Text(
                            'FLOAT+',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              color: FloatColors.gold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (!mon.isFloatPlus)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Subscribe to FLOAT+ to reveal everyone who popped your balloon.',
                            style: TextStyle(fontSize: 12.5, color: FloatColors.mutedText),
                          ),
                          const SizedBox(height: 10),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: FloatColors.gold,
                              foregroundColor: const Color(0xFF07090F),
                            ),
                            onPressed: () => widget.controller.setTab(AppTab.explore),
                            child: const Text('Open FLOAT+ Store',
                                style: TextStyle(fontWeight: FontWeight.w900)),
                          ),
                        ],
                      )
                    else if (_popLog.isEmpty)
                      const Text(
                        'Nobody has popped your balloon yet.',
                        style: TextStyle(fontSize: 12.5, color: FloatColors.mutedText),
                      )
                    else
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: _popLog.map((e) {
                          return Container(
                            width: 185,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.04),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.08)),
                            ),
                            child: Row(
                              children: [
                                FloatAvatar(
                                  imageUrl: e.popper.avatarUrl,
                                  name: e.popper.displayName,
                                  size: 36,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${e.popper.displayName}, ${e.popper.age}',
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700, fontSize: 12),
                                      ),
                                      const Text(
                                        '💥 Popped you',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: FloatColors.coralSoft,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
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

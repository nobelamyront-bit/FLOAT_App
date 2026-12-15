import 'dart:math';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../models/float_models.dart';
import '../theme/float_theme.dart';
import '../utils/compatibility.dart';

class BalloonCard extends StatefulWidget {
  final Profile viewer;
  final Profile profile;
  final DailyPick? pick;
  final int pickIndex;
  final int totalPicks;
  final ValueChanged<String> onDecide;
  final ValueChanged<String>? onReportBlock;

  const BalloonCard({
    super.key,
    required this.viewer,
    required this.profile,
    required this.pick,
    required this.pickIndex,
    required this.totalPicks,
    required this.onDecide,
    this.onReportBlock,
  });

  @override
  State<BalloonCard> createState() => _BalloonCardState();
}

class _BalloonCardState extends State<BalloonCard> with TickerProviderStateMixin {
  Offset _dragOffset = Offset.zero;
  String _animState = 'idle'; // idle | popping | floating
  late final AnimationController _burstController;
  late final AnimationController _floatExitController;

  @override
  void initState() {
    super.initState();
    _burstController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _floatExitController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 460),
    );
  }

  @override
  void didUpdateWidget(covariant BalloonCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profile.id != widget.profile.id) {
      _dragOffset = Offset.zero;
      _animState = 'idle';
      _burstController.reset();
      _floatExitController.reset();
    }
  }

  @override
  void dispose() {
    _burstController.dispose();
    _floatExitController.dispose();
    super.dispose();
  }

  Future<void> _triggerPop() async {
    if (_animState != 'idle') return;
    HapticFeedback.heavyImpact();
    setState(() => _animState = 'popping');
    await _burstController.forward(from: 0);
    if (mounted) widget.onDecide('pop');
  }

  Future<void> _triggerFloat() async {
    if (_animState != 'idle') return;
    HapticFeedback.lightImpact();
    setState(() => _animState = 'floating');
    await _floatExitController.forward(from: 0);
    if (mounted) widget.onDecide('float');
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.profile;
    final isWildcard = widget.pick?.isWildcard ?? false;
    final isSuperFloat = widget.pick?.isSuperFloat ?? false;
    final distKm = max(1, haversineKm(widget.viewer.lat, widget.viewer.lng, p.lat, p.lng).round());

    final dragProgressX = (_dragOffset.dx / 120).clamp(-1.0, 1.0);
    final showPopStamp = _dragOffset.dx < -35;
    final showFloatStamp = _dragOffset.dx > 35 || _dragOffset.dy < -45;

    return Column(
      children: [
        Stack(
          alignment: Alignment.center,
          children: [
            AnimatedBuilder(
              animation: Listenable.merge([_burstController, _floatExitController]),
              builder: (context, child) {
                var scale = 1.0;
                var opacity = 1.0;
                var translate = _dragOffset;
                var angle = dragProgressX * 0.08;

                if (_animState == 'popping') {
                  final t = Curves.easeOutBack.transform(_burstController.value);
                  scale = 1.0 + 0.12 * t;
                  opacity = (1.0 - _burstController.value).clamp(0.0, 1.0);
                  angle += 0.04 * _burstController.value;
                } else if (_animState == 'floating') {
                  final t = Curves.easeInCubic.transform(_floatExitController.value);
                  translate = Offset(_dragOffset.dx, _dragOffset.dy - 110 * t);
                  scale = 1.0 - 0.06 * t;
                  opacity = (1.0 - t).clamp(0.0, 1.0);
                }

                return Opacity(
                  opacity: opacity,
                  child: Transform.translate(
                    offset: translate,
                    child: Transform.rotate(
                      angle: angle,
                      child: Transform.scale(scale: scale, child: child),
                    ),
                  ),
                );
              },
              child: GestureDetector(
                onPanUpdate: _animState == 'idle'
                    ? (details) {
                        setState(() {
                          _dragOffset += details.delta;
                        });
                      }
                    : null,
                onPanEnd: _animState == 'idle'
                    ? (details) {
                        if (_dragOffset.dx < -95) {
                          _triggerPop();
                        } else if (_dragOffset.dx > 95 || _dragOffset.dy < -95) {
                          _triggerFloat();
                        } else {
                          setState(() => _dragOffset = Offset.zero);
                        }
                      }
                    : null,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: FloatTheme.cardDecoration(highlighted: isWildcard || isSuperFloat),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Photo Frame
                      Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(20),
                            child: AspectRatio(
                              aspectRatio: 1.08,
                              child: Image.network(
                                p.avatarUrl,
                                fit: BoxFit.cover,
                                alignment: Alignment.topCenter,
                                errorBuilder: (_, _, _) => Container(
                                  color: const Color(0xFF0F172A),
                                  alignment: Alignment.center,
                                  child: Text(
                                    p.displayName,
                                    style: const TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w800,
                                      color: FloatColors.champagne,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (widget.onReportBlock != null)
                            Positioned(
                              top: 10,
                              left: 10,
                              child: InkWell(
                                onTap: () => widget.onReportBlock!(p.id),
                                borderRadius: BorderRadius.circular(999),
                                child: Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: FloatColors.deepSurface.withValues(alpha: 0.78),
                                    shape: BoxShape.circle,
                                    border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
                                  ),
                                  child: const Icon(
                                    Icons.flag_outlined,
                                    size: 16,
                                    color: FloatColors.mutedText,
                                  ),
                                ),
                              ),
                            ),
                          Positioned(
                            top: 10,
                            right: 10,
                            child: Wrap(
                              spacing: 6,
                              children: [
                                if (isSuperFloat)
                                  _BadgePill(
                                    label: 'SUPER FLOAT',
                                    bg: FloatColors.emeraldFloat,
                                    fg: const Color(0xFF07090F),
                                    icon: Icons.auto_awesome,
                                  ),
                                if (isWildcard)
                                  _BadgePill(
                                    label: 'WILDCARD',
                                    bg: FloatColors.gold,
                                    fg: const Color(0xFF07090F),
                                    icon: Icons.shuffle,
                                  ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: FloatColors.deepSurface.withValues(alpha: 0.78),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.people_outline,
                                          size: 14, color: Color(0xFFCBD5E1)),
                                      const SizedBox(width: 5),
                                      Text(
                                        'Popped: ${p.isGhost ? '?' : p.poppedCount}',
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: FloatColors.ivoryText,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (showPopStamp)
                            Positioned(
                              bottom: 16,
                              right: 16,
                              child: _SwipeStamp(
                                label: '💥 POP',
                                color: FloatColors.crimsonPop,
                              ),
                            ),
                          if (showFloatStamp)
                            Positioned(
                              bottom: 16,
                              left: 16,
                              child: _SwipeStamp(
                                label: '🎈 FLOAT',
                                color: FloatColors.emeraldFloat,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      // Name + Verified + Counter
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          '${p.displayName}, ${p.age}',
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 24,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: -0.4,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Container(
                                        width: 20,
                                        height: 20,
                                        decoration: const BoxDecoration(
                                          color: Color(0xFF0EA5E9),
                                          shape: BoxShape.circle,
                                        ),
                                        alignment: Alignment.center,
                                        child: const Icon(Icons.check,
                                            size: 13, color: Colors.white),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  '${widget.pickIndex + 1}/${widget.totalPicks}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: FloatColors.mutedText,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${p.city} • $distKm km away • ${p.gender}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: FloatColors.mutedText,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              p.bio,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                height: 1.45,
                                color: const Color(0xFFCBD5E1).withValues(alpha: 0.92),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: List.generate(p.tags.length, (i) {
                                final shortTag = p.tags[i].split(' vs ').first;
                                final emoji = i == 0 ? '☀️' : (i == 1 ? '🍴' : '🎲');
                                return Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 7),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.06),
                                    borderRadius: BorderRadius.circular(999),
                                    border:
                                        Border.all(color: Colors.white.withValues(alpha: 0.1)),
                                  ),
                                  child: Text(
                                    '$emoji  $shortTag',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFFE2E8F0),
                                    ),
                                  ),
                                );
                              }),
                            ),
                            const SizedBox(height: 6),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Pop Particle Burst Painter
            if (_animState == 'popping')
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _burstController,
                    builder: (_, _) => CustomPaint(
                      painter: _PopBurstPainter(_burstController.value),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 22),

        // POP & FLOAT Orbs
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _ActionOrb(
              emoji: '💥',
              label: 'POP',
              borderColor: FloatColors.crimsonPop,
              glowColor: FloatColors.crimsonPop,
              enabled: _animState == 'idle',
              onTap: _triggerPop,
            ),
            Container(
              width: 1,
              height: 76,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    FloatColors.gold.withValues(alpha: 0.35),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
            _ActionOrb(
              emoji: '🎈',
              label: 'FLOAT',
              borderColor: FloatColors.emeraldFloat,
              glowColor: FloatColors.emeraldFloat,
              enabled: _animState == 'idle',
              onTap: _triggerFloat,
              orbitalRing: true,
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 48,
              height: 1,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.transparent, FloatColors.gold.withValues(alpha: 0.35)],
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 10),
              child: Text(
                'SWIPE OR TAP • CHOOSE YOUR VIBE',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2.2,
                  color: FloatColors.mutedText,
                ),
              ),
            ),
            Container(
              width: 48,
              height: 1,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [FloatColors.gold.withValues(alpha: 0.35), Colors.transparent],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ActionOrb extends StatelessWidget {
  final String emoji;
  final String label;
  final Color borderColor;
  final Color glowColor;
  final bool enabled;
  final VoidCallback onTap;
  final bool orbitalRing;

  const _ActionOrb({
    required this.emoji,
    required this.label,
    required this.borderColor,
    required this.glowColor,
    required this.enabled,
    required this.onTap,
    this.orbitalRing = false,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        if (orbitalRing)
          Transform.rotate(
            angle: -0.2,
            child: Container(
              width: 128,
              height: 128,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: borderColor.withValues(alpha: 0.25)),
              ),
            ),
          ),
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: enabled ? onTap : null,
            customBorder: const CircleBorder(),
            child: Container(
              width: 112,
              height: 112,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: borderColor.withValues(alpha: 0.85), width: 2),
                gradient: RadialGradient(
                  center: const Alignment(0, -0.3),
                  colors: [
                    glowColor.withValues(alpha: 0.24),
                    const Color(0xF20E111A),
                  ],
                ),
                boxShadow: [
                  BoxShadow(
                    color: glowColor.withValues(alpha: 0.35),
                    blurRadius: 28,
                  ),
                ],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(emoji, style: const TextStyle(fontSize: 26)),
                  const SizedBox(height: 4),
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 2.2,
                      color: Colors.white,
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
}

class _BadgePill extends StatelessWidget {
  final String label;
  final Color bg;
  final Color fg;
  final IconData icon;

  const _BadgePill({
    required this.label,
    required this.bg,
    required this.fg,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: fg),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: fg),
          ),
        ],
      ),
    );
  }
}

class _SwipeStamp extends StatelessWidget {
  final String label;
  final Color color;

  const _SwipeStamp({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: FloatColors.obsidian.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color, width: 2),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.5,
          color: color,
        ),
      ),
    );
  }
}

class _PopBurstPainter extends CustomPainter {
  final double progress;
  _PopBurstPainter(this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final ringPaint = Paint()
      ..color = FloatColors.crimsonPop.withValues(alpha: (1 - progress).clamp(0, 1))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4 * (1 - progress * 0.5);
    canvas.drawCircle(center, 36 + 110 * progress, ringPaint);

    const colors = [
      FloatColors.crimsonPop,
      FloatColors.amber,
      Color(0xFFF6DFC2),
      FloatColors.crimsonPop,
      FloatColors.gold,
      FloatColors.crimsonPop,
      FloatColors.amber,
      Colors.white,
    ];

    for (var i = 0; i < 8; i++) {
      final angle = (pi * 2 / 8) * i + 0.3;
      final dist = 25 + 115 * Curves.easeOut.transform(progress);
      final pos = center + Offset(cos(angle) * dist, sin(angle) * dist);
      final paint = Paint()
        ..color = colors[i].withValues(alpha: (1 - progress).clamp(0, 1));
      canvas.drawCircle(pos, (7 * (1 - progress * 0.5)).clamp(2, 8), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _PopBurstPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

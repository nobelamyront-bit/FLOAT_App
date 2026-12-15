import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../models/float_models.dart';
import '../theme/float_theme.dart';

class CountdownClock extends StatefulWidget {
  final BackendMode backendMode;
  final bool isReckoningTime;
  final bool isEarlyBirdHour;
  final bool isFloatPlus;
  final VoidCallback onAdvanceTo8PM;
  final VoidCallback onAdvanceTo6PM;
  final VoidCallback onOpenReckoning;

  const CountdownClock({
    super.key,
    required this.backendMode,
    required this.isReckoningTime,
    required this.isEarlyBirdHour,
    required this.isFloatPlus,
    required this.onAdvanceTo8PM,
    required this.onAdvanceTo6PM,
    required this.onOpenReckoning,
  });

  @override
  State<CountdownClock> createState() => _CountdownClockState();
}

class _CountdownClockState extends State<CountdownClock> {
  late Timer _timer;
  Duration _remaining = const Duration(hours: 8);

  @override
  void initState() {
    super.initState();
    _recompute();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _recompute());
  }

  @override
  void didUpdateWidget(covariant CountdownClock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isFloatPlus != widget.isFloatPlus) {
      _recompute();
    }
  }

  void _recompute() {
    final targetHour = widget.isFloatPlus ? 18 : 20;
    final now = DateTime.now();
    var target = DateTime(now.year, now.month, now.day, targetHour);
    if (!now.isBefore(target)) {
      target = target.add(const Duration(days: 1));
    }
    if (mounted) {
      setState(() {
        _remaining = target.difference(now);
      });
    }
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  String _formatClock() {
    if (widget.isReckoningTime) return '00:00:00';
    final total = _remaining.inSeconds.clamp(0, 86400);
    final h = (total ~/ 3600).toString().padLeft(2, '0');
    final m = ((total % 3600) ~/ 60).toString().padLeft(2, '0');
    final s = (total % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final statusLabel = widget.isReckoningTime
        ? (widget.isEarlyBirdHour ? '6:00 PM EARLY BIRD LIVE' : 'RECKONING IS LIVE')
        : 'TIME LEFT';

    final subLabel = widget.isReckoningTime
        ? 'SURVIVORS AWAIT YOUR DECISION'
        : (widget.isFloatPlus
            ? 'EARLY BIRD • LET THE CONNECTION BEGIN'
            : 'LET THE CONNECTION BEGIN');

    final buttonLabel = widget.backendMode == BackendMode.cloud
        ? (widget.isFloatPlus ? 'Check 6:00 PM Early Bird' : 'Check 8:00 PM Reckoning')
        : (widget.isFloatPlus ? 'Simulate 6:00 PM Reckoning' : 'Simulate 8:00 PM Reckoning');

    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.only(top: 14, bottom: 8),
          decoration: BoxDecoration(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(140)),
            border: Border(
              top: BorderSide(color: FloatColors.amber.withValues(alpha: 0.38), width: 1.1),
            ),
            gradient: const RadialGradient(
              center: Alignment(0, -0.7),
              radius: 0.9,
              colors: [
                Color(0x38FB923C),
                Color(0x000F172A),
              ],
            ),
          ),
          child: Column(
            children: [
              Text(
                statusLabel,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 3.4,
                  color: FloatColors.champagne.withValues(alpha: 0.8),
                ),
              ),
              const SizedBox(height: 4),
              ShaderMask(
                shaderCallback: (bounds) => const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xFFFDE68A),
                    Color(0xFFFB923C),
                    Color(0xFFF59E0B),
                  ],
                ).createShader(bounds),
                child: Text(
                  _formatClock(),
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 38,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 3,
                    color: Colors.white,
                    shadows: [
                      Shadow(
                        color: Color(0x73FB923C),
                        blurRadius: 18,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 48,
              height: 1,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.transparent, FloatColors.amber.withValues(alpha: 0.55)],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text(
                subLabel,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2.3,
                  color: FloatColors.champagne.withValues(alpha: 0.72),
                ),
              ),
            ),
            Container(
              width: 48,
              height: 1,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [FloatColors.amber.withValues(alpha: 0.55), Colors.transparent],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (!widget.isReckoningTime)
          InkWell(
            onTap: widget.isFloatPlus ? widget.onAdvanceTo6PM : widget.onAdvanceTo8PM,
            borderRadius: BorderRadius.circular(999),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: FloatColors.champagne.withValues(alpha: 0.2)),
              ),
              child: Text(
                buttonLabel.toUpperCase(),
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.6,
                  color: Color(0xFFFDE68A),
                ),
              ),
            ),
          )
        else
          InkWell(
            onTap: widget.onOpenReckoning,
            borderRadius: BorderRadius.circular(999),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                gradient: const LinearGradient(
                  colors: [FloatColors.crimsonPop, Color(0xFFF97316)],
                ),
              ),
              child: const Text(
                'VIEW RECKONING SURVIVORS →',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.6,
                  color: Colors.white,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

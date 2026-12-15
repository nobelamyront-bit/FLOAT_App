import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../theme/float_theme.dart';
import '../widgets/float_brand_logo.dart';

class SplashScreen extends StatefulWidget {
  final VoidCallback onComplete;

  const SplashScreen({super.key, required this.onComplete});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fadeAnim;
  late final Animation<double> _scaleAnim;
  bool _exiting = false;
  Timer? _autoTimer;
  Timer? _doneTimer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..forward();
    _fadeAnim = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _scaleAnim = Tween<double>(begin: 0.92, end: 1.0)
        .animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutBack));

    _autoTimer = Timer(const Duration(milliseconds: 2050), _startExit);
  }

  void _startExit() {
    if (_exiting || !mounted) return;
    setState(() => _exiting = true);
    _doneTimer = Timer(const Duration(milliseconds: 350), () {
      if (mounted) widget.onComplete();
    });
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    _doneTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
        opacity: _exiting ? 0 : 1,
        duration: const Duration(milliseconds: 350),
        child: Container(
          decoration: const BoxDecoration(
            color: Color(0xFF030407),
            gradient: RadialGradient(
              radius: 0.9,
              colors: [Color(0x1CE7C69C), Color(0xFF030407)],
            ),
          ),
          child: SafeArea(
            child: Stack(
              children: [
                Center(
                  child: FadeTransition(
                    opacity: _fadeAnim,
                    child: ScaleTransition(
                      scale: _scaleAnim,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const FloatBrandLogo(width: 150, height: 190, glow: true),
                          const SizedBox(height: 22),
                          const Text(
                            'FLOAT',
                            style: TextStyle(
                              fontSize: 34,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 12,
                              color: Color(0xFFF7E4CA),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'MEET • CONNECT • BELONG',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 4,
                              color: FloatColors.champagne.withValues(alpha: 0.55),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
  }
}

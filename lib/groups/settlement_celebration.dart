import 'dart:math';
import 'package:flutter/material.dart';

/// Shows the settlement celebration overlay as a full-screen dialog.
Future<void> showSettlementCelebration(
  BuildContext context, {
  required String payerName,
  required String amount,
}) {
  return showGeneralDialog(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Settlement Celebration',
    barrierColor: Colors.black.withOpacity(0.75),
    transitionDuration: const Duration(milliseconds: 400),
    pageBuilder: (context, animation, secondaryAnimation) {
      return _SettlementCelebrationOverlay(
        payerName: payerName,
        amount: amount,
      );
    },
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      return FadeTransition(opacity: animation, child: child);
    },
  );
}

class _SettlementCelebrationOverlay extends StatefulWidget {
  final String payerName;
  final String amount;

  const _SettlementCelebrationOverlay({
    required this.payerName,
    required this.amount,
  });

  @override
  State<_SettlementCelebrationOverlay> createState() =>
      _SettlementCelebrationOverlayState();
}

class _SettlementCelebrationOverlayState
    extends State<_SettlementCelebrationOverlay>
    with TickerProviderStateMixin {
  late AnimationController _cardController;
  late AnimationController _particleController;
  late AnimationController _shimmerController;

  late Animation<double> _cardScale;
  late Animation<double> _cardOpacity;
  late Animation<Offset> _cardSlide;
  late Animation<double> _iconBounce;
  late Animation<double> _shimmer;

  final List<_Particle> _particles = [];
  final Random _random = Random();

  @override
  void initState() {
    super.initState();

    // Card entrance animation
    _cardController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );

    _cardScale = Tween<double>(begin: 0.5, end: 1.0).animate(
      CurvedAnimation(parent: _cardController, curve: Curves.elasticOut),
    );

    _cardOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _cardController,
        curve: const Interval(0.0, 0.4, curve: Curves.easeIn),
      ),
    );

    _cardSlide = Tween<Offset>(
      begin: const Offset(0, 0.15),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _cardController, curve: Curves.easeOutCubic),
    );

    _iconBounce = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _cardController,
        curve: const Interval(0.3, 1.0, curve: Curves.elasticOut),
      ),
    );

    // Particle animation
    _particleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );

    // Shimmer animation
    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();

    _shimmer = Tween<double>(begin: -1.0, end: 2.0).animate(
      CurvedAnimation(parent: _shimmerController, curve: Curves.easeInOut),
    );

    // Generate particles
    _generateParticles();

    // Start animations
    _cardController.forward();
    Future.delayed(const Duration(milliseconds: 150), () {
      if (mounted) _particleController.forward();
    });

    // Auto-dismiss after 3.5 seconds
    Future.delayed(const Duration(milliseconds: 3500), () {
      if (mounted) Navigator.of(context).pop();
    });
  }

  void _generateParticles() {
    final colors = [
      const Color(0xFF6C63FF),
      const Color(0xFF22D3EE),
      const Color(0xFF34D399),
      const Color(0xFFF59E0B),
      const Color(0xFFF472B6),
      const Color(0xFFFBBF24),
      const Color(0xFF60A5FA),
      Colors.white,
    ];

    for (int i = 0; i < 60; i++) {
      _particles.add(_Particle(
        x: _random.nextDouble(),
        y: _random.nextDouble() * 0.4 + 0.1,
        color: colors[_random.nextInt(colors.length)],
        size: _random.nextDouble() * 8 + 4,
        vx: (_random.nextDouble() - 0.5) * 2.5,
        vy: _random.nextDouble() * 2 + 1,
        rotation: _random.nextDouble() * 2 * pi,
        isCircle: _random.nextBool(),
        delay: _random.nextDouble() * 0.4,
      ));
    }
  }

  @override
  void dispose() {
    _cardController.dispose();
    _particleController.dispose();
    _shimmerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.of(context).pop(),
      child: Material(
        color: Colors.transparent,
        child: Stack(
          children: [
            // Particle layer
            AnimatedBuilder(
              animation: _particleController,
              builder: (context, child) {
                return CustomPaint(
                  painter: _ParticlePainter(
                    particles: _particles,
                    progress: _particleController.value,
                  ),
                  size: MediaQuery.of(context).size,
                );
              },
            ),

            // Card
            Center(
              child: AnimatedBuilder(
                animation: _cardController,
                builder: (context, child) {
                  return FadeTransition(
                    opacity: _cardOpacity,
                    child: SlideTransition(
                      position: _cardSlide,
                      child: ScaleTransition(
                        scale: _cardScale,
                        child: child,
                      ),
                    ),
                  );
                },
                child: _buildCard(),
              ),
            ),

            // Tap to dismiss hint
            Positioned(
              bottom: 48,
              left: 0,
              right: 0,
              child: AnimatedBuilder(
                animation: _cardController,
                builder: (context, child) {
                  return Opacity(
                    opacity: _cardController.value,
                    child: child,
                  );
                },
                child: const Center(
                  child: Text(
                    'Tap anywhere to dismiss',
                    style: TextStyle(
                      color: Colors.white54,
                      fontSize: 12,
                      fontFamily: 'Montserrat_400',
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCard() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 32),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF1A1A2E),
            Color(0xFF16213E),
            Color(0xFF0F3460),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF6C63FF).withOpacity(0.4),
            blurRadius: 40,
            spreadRadius: 0,
            offset: const Offset(0, 16),
          ),
          BoxShadow(
            color: Colors.black.withOpacity(0.6),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
        border: Border.all(
          color: Colors.white.withOpacity(0.1),
          width: 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Stack(
          children: [
            // Shimmer overlay
            AnimatedBuilder(
              animation: _shimmer,
              builder: (context, child) {
                return Positioned.fill(
                  child: ShaderMask(
                    blendMode: BlendMode.srcATop,
                    shaderCallback: (bounds) {
                      return LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Colors.transparent,
                          Colors.white.withOpacity(0.04),
                          Colors.transparent,
                        ],
                        stops: [
                          (_shimmer.value - 0.4).clamp(0.0, 1.0),
                          _shimmer.value.clamp(0.0, 1.0),
                          (_shimmer.value + 0.4).clamp(0.0, 1.0),
                        ],
                      ).createShader(bounds);
                    },
                    child: Container(color: Colors.white.withOpacity(0.05)),
                  ),
                );
              },
            ),

            // Content
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 36, 28, 32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Animated icon
                  AnimatedBuilder(
                    animation: _iconBounce,
                    builder: (context, child) {
                      return Transform.scale(
                        scale: _iconBounce.value,
                        child: child,
                      );
                    },
                    child: Container(
                      width: 88,
                      height: 88,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color(0xFF34D399),
                            Color(0xFF059669),
                          ],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF34D399).withOpacity(0.5),
                            blurRadius: 24,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.check_rounded,
                        color: Colors.white,
                        size: 48,
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Greeting
                  const Text(
                    'All Settled! 🎉',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      fontFamily: 'Montserrat_700',
                      letterSpacing: -0.5,
                    ),
                    textAlign: TextAlign.center,
                  ),

                  const SizedBox(height: 8),

                  // Subtitle
                  RichText(
                    textAlign: TextAlign.center,
                    text: TextSpan(
                      style: const TextStyle(
                        fontFamily: 'Montserrat_400',
                        fontSize: 14,
                        color: Colors.white70,
                        height: 1.5,
                      ),
                      children: [
                        TextSpan(text: widget.payerName),
                        const TextSpan(text: "'s payment of "),
                        TextSpan(
                          text: '₹${widget.amount}',
                          style: const TextStyle(
                            color: Color(0xFF34D399),
                            fontFamily: 'Montserrat_600',
                          ),
                        ),
                        const TextSpan(text: ' has been confirmed.'),
                      ],
                    ),
                  ),

                  const SizedBox(height: 28),

                  // Divider
                  Container(
                    height: 1,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.transparent,
                          Colors.white.withOpacity(0.15),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Trust message
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.verified_rounded,
                        size: 14,
                        color: Colors.white.withOpacity(0.5),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Balances updated automatically',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.4),
                          fontSize: 11,
                          fontFamily: 'Montserrat_400',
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
  }
}

// ─── Particle Model ───────────────────────────────────────────────────────────

class _Particle {
  final double x;
  final double y;
  final Color color;
  final double size;
  final double vx;
  final double vy;
  final double rotation;
  final bool isCircle;
  final double delay;

  _Particle({
    required this.x,
    required this.y,
    required this.color,
    required this.size,
    required this.vx,
    required this.vy,
    required this.rotation,
    required this.isCircle,
    required this.delay,
  });
}

// ─── Particle Painter ─────────────────────────────────────────────────────────

class _ParticlePainter extends CustomPainter {
  final List<_Particle> particles;
  final double progress;

  _ParticlePainter({required this.particles, required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in particles) {
      final effectiveProgress =
          ((progress - p.delay) / (1 - p.delay)).clamp(0.0, 1.0);
      if (effectiveProgress <= 0) continue;

      final opacity = (1.0 - effectiveProgress * 0.8).clamp(0.0, 1.0);
      final px = p.x * size.width + p.vx * effectiveProgress * size.width * 0.3;
      final py = p.y * size.height +
          p.vy * effectiveProgress * size.height * 0.4 +
          effectiveProgress * effectiveProgress * size.height * 0.2;

      final paint = Paint()
        ..color = p.color.withOpacity(opacity)
        ..style = PaintingStyle.fill;

      canvas.save();
      canvas.translate(px, py);
      canvas.rotate(p.rotation + effectiveProgress * 4);

      if (p.isCircle) {
        canvas.drawCircle(Offset.zero, p.size / 2, paint);
      } else {
        final rect = Rect.fromCenter(
          center: Offset.zero,
          width: p.size,
          height: p.size * 0.6,
        );
        canvas.drawRect(rect, paint);
      }

      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ParticlePainter oldDelegate) =>
      oldDelegate.progress != progress;
}

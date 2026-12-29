import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// Banda de marca del acceso: azul sólido, cuadrícula y dos anillos que giran,
/// los mismos elementos del panel de Interactive Core.
class LoginBackground extends StatefulWidget {
  const LoginBackground({super.key});

  @override
  State<LoginBackground> createState() => _LoginBackgroundState();
}

class _LoginBackgroundState extends State<LoginBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _orbit = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 96),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _orbit.reset();
    } else if (!_orbit.isAnimating) {
      _orbit.repeat();
    }
  }

  @override
  void dispose() {
    _orbit.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: IgnorePointer(
        child: RepaintBoundary(
          child: ColoredBox(
            color: AppColors.brandPanel,
            child: CustomPaint(painter: _BrandPainter(_orbit)),
          ),
        ),
      ),
    );
  }
}

class _BrandPainter extends CustomPainter {
  _BrandPainter(this.phase) : super(repaint: phase);

  static const _gridStep = 48.0;
  static const _dashes = 48;

  final Animation<double> phase;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final grid = Paint()..color = Colors.white.withValues(alpha: .03);
    for (var x = 0.0; x < size.width; x += _gridStep) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (var y = 0.0; y < size.height; y += _gridStep) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    final center = size.center(Offset.zero);
    const outer = 142.0;
    const inner = 104.0;
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..color = AppColors.brandAccent.withValues(alpha: .22);
    canvas.drawCircle(center, outer, ring);

    final angle = phase.value * 6 * math.pi - math.pi / 3;
    canvas.drawCircle(
      center + Offset.fromDirection(angle, outer),
      4,
      Paint()..color = AppColors.brandAccent,
    );

    ring.color = Colors.white.withValues(alpha: .2);
    final start = -phase.value * 8 * math.pi;
    const step = 2 * math.pi / _dashes;
    final bounds = Rect.fromCircle(center: center, radius: inner);
    for (var i = 0; i < _dashes; i++) {
      canvas.drawArc(bounds, start + i * step, step * .55, false, ring);
    }
  }

  @override
  bool shouldRepaint(covariant _BrandPainter oldDelegate) =>
      phase != oldDelegate.phase;
}

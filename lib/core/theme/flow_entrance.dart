import 'package:flutter/material.dart';

import 'app_motion.dart';

/// Entrada de un contenido: aparece y sube unos píxeles hasta su lugar.
class FlowEntrance extends StatelessWidget {
  const FlowEntrance({
    super.key,
    required this.child,
    this.distance = AppMotion.contentDistance,
    this.duration = AppMotion.content,
    this.delay = Duration.zero,
  });

  final Widget child;
  final double distance;
  final Duration duration;
  final Duration delay;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: (duration + delay).inMilliseconds.toDouble()),
      duration: duration + delay,
      child: child,
      builder: (context, elapsed, child) {
        final time = elapsed - delay.inMilliseconds;
        final slide = AppMotion.enter.transform(
          (time / duration.inMilliseconds).clamp(0.0, 1.0),
        );
        final opacity = AppMotion.enter.transform(
          (time / AppMotion.screen.inMilliseconds).clamp(0.0, 1.0),
        );
        return Opacity(
          opacity: opacity,
          alwaysIncludeSemantics: true,
          child: Transform.translate(
            offset: Offset(0, distance * (1 - slide)),
            transformHitTests: false,
            child: child,
          ),
        );
      },
    );
  }
}

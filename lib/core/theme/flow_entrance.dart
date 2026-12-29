import 'package:flutter/material.dart';

class FlowEntrance extends StatelessWidget {
  const FlowEntrance({
    super.key,
    required this.child,
    this.distance = 8,
    this.duration = const Duration(milliseconds: 320),
    this.delay = Duration.zero,
  });

  static const curve = Cubic(.22, 1, .36, 1);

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
        final slide = curve.transform(
          (time / duration.inMilliseconds).clamp(0.0, 1.0),
        );
        final opacity = curve.transform((time / 150).clamp(0.0, 1.0));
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

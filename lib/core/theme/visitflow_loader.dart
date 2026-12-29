import 'package:flutter/material.dart';

import 'app_colors.dart';

class VisitFlowLoader extends StatelessWidget {
  const VisitFlowLoader({super.key, this.size = 72, required this.label});

  final double size;
  final String label;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Semantics(
      label: label,
      liveRegion: true,
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: CircularProgressIndicator(
                value: reduceMotion ? .76 : null,
                color: context.colors.brand,
                backgroundColor: context.colors.border,
                strokeWidth: size >= 48 ? 3 : 2,
                strokeCap: StrokeCap.round,
              ),
            ),
            Container(
              width: size * .72,
              height: size * .72,
              decoration: BoxDecoration(
                color: context.colors.brand,
                shape: BoxShape.circle,
              ),
              padding: EdgeInsets.all(size * .07),
              child: Image.asset(
                'assets/branding/core_visit_point.png',
                excludeFromSemantics: true,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

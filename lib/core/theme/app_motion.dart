import 'package:flutter/material.dart';

/// Sistema de movimiento de Interactive Core (shared/motion/motionSystem.js):
/// los mismos tiempos, distancias y curvas. Toda animación nueva usa estos
/// valores y respeta «quitar animaciones» del teléfono.
abstract final class AppMotion {
  static const quick = Duration(milliseconds: 180);
  static const screen = Duration(milliseconds: 150);
  static const content = Duration(milliseconds: 320);
  static const emphasis = Duration(milliseconds: 480);
  static const brand = Duration(milliseconds: 680);
  static const stagger = Duration(milliseconds: 60);

  static const contentDistance = 8.0;
  static const emphasisDistance = 24.0;

  static const enter = Cubic(.22, 1, .36, 1);
  static const exit = Cubic(.4, 0, 1, 1);

  /// Ventanas: fundido y escala desde 96 %, como en Interactive Core.
  static const dialogIn = Duration(milliseconds: 200);
  static const dialogOut = Duration(milliseconds: 150);
  static const dialogScale = .96;

  /// Destello de las siluetas de carga.
  static const shimmer = Duration(milliseconds: 1800);

  /// [duration], o cero si la persona pidió quitar las animaciones.
  static Duration of(BuildContext context, Duration duration) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;
}

/// [showDialog] con la entrada y la salida de las ventanas de Interactive Core.
Future<T?> showAppDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) {
  final navigator = Navigator.of(context, rootNavigator: true);
  final themes = InheritedTheme.capture(from: context, to: navigator.context);
  final still = MediaQuery.disableAnimationsOf(context);
  return navigator.push(
    _AppDialogRoute<T>(
      still: still,
      barrierDismissible: barrierDismissible,
      barrierColor: Colors.black54,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      pageBuilder: (context, _, _) =>
          SafeArea(child: themes.wrap(Builder(builder: builder))),
      transitionBuilder: (context, animation, _, child) {
        if (still) return child;
        final curved = CurvedAnimation(
          parent: animation,
          curve: AppMotion.enter,
          reverseCurve: AppMotion.exit.flipped,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween(
              begin: AppMotion.dialogScale,
              end: 1.0,
            ).animate(curved),
            child: child,
          ),
        );
      },
    ),
  );
}

class _AppDialogRoute<T> extends RawDialogRoute<T> {
  _AppDialogRoute({
    required this.still,
    required super.pageBuilder,
    required super.transitionBuilder,
    super.barrierDismissible,
    super.barrierColor,
    super.barrierLabel,
  });

  final bool still;

  @override
  Duration get transitionDuration => still ? Duration.zero : AppMotion.dialogIn;

  @override
  Duration get reverseTransitionDuration =>
      still ? Duration.zero : AppMotion.dialogOut;
}

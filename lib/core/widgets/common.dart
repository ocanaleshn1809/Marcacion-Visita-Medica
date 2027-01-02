import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_motion.dart';
import '../theme/app_theme.dart';
import '../theme/flow_entrance.dart';

/// Tarjeta común: blanca, borde gris, esquinas de 12 y sombra ligera.
class SurfaceCard extends StatelessWidget {
  const SurfaceCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: context.colors.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D000000),
            blurRadius: 2,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: child,
    );
  }
}

enum StatusTone {
  success,
  warning,
  danger,
  rescheduled,
  brand,
  neutral,

  /// Contador sobre el fondo de la pantalla, donde el gris claro se pierde.
  count;

  (Color ink, Color surface) of(AppColors colors) => switch (this) {
    success => (colors.successInk, colors.successSurface),
    warning => (colors.warningInk, colors.warningSurface),
    danger => (colors.dangerInk, colors.dangerSurface),
    rescheduled => (colors.rescheduledInk, colors.rescheduledSurface),
    brand => (colors.brandInk, colors.brandSurface),
    neutral => (colors.textSecondary, colors.neutralSurface),
    count => (colors.textPrimary, colors.border),
  };
}

/// Etiqueta de estado común. El texto nunca se parte en dos renglones.
class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    this.tone = StatusTone.neutral,
    this.icon,
    this.leading,
  });

  final String label;
  final StatusTone tone;
  final IconData? icon;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final (ink, surface) = tone.of(context.colors);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: ShapeDecoration(color: surface, shape: const StadiumBorder()),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leading case final leading?) ...[
            leading,
            const SizedBox(width: 5),
          ] else if (icon case final icon?) ...[
            Icon(icon, size: 14, color: ink),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: ink,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Aviso de error común, con acción opcional.
class ErrorNotice extends StatelessWidget {
  const ErrorNotice({
    super.key,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: EdgeInsets.fromLTRB(14, 12, 14, onAction == null ? 12 : 2),
        decoration: BoxDecoration(
          color: context.colors.dangerSurface,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: context.colors.dangerBorder),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: 20,
              color: context.colors.danger,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    message,
                    style: TextStyle(
                      color: context.colors.dangerInk,
                      fontSize: 14,
                    ),
                  ),
                  if (onAction != null)
                    TextButton(
                      onPressed: onAction,
                      style: TextButton.styleFrom(
                        foregroundColor: context.colors.dangerInk,
                        padding: EdgeInsets.zero,
                      ),
                      child: Text(actionLabel ?? 'Reintentar'),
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

/// Recuadro gris que agrupa datos de solo lectura.
class InsetPanel extends StatelessWidget {
  const InsetPanel({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return FlowEntrance(
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: context.colors.surfaceInset,
          borderRadius: BorderRadius.circular(AppRadius.control),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (index, child) in children.indexed) ...[
              if (index > 0) const SizedBox(height: 12),
              child,
            ],
          ],
        ),
      ),
    );
  }
}

/// Rótulo gris arriba y valor debajo; «—» si no hay dato. Con [icon], va en un
/// recuadro a la izquierda, como en los detalles de Interactive Core.
class InfoField extends StatelessWidget {
  const InfoField({
    super.key,
    required this.label,
    required this.value,
    this.icon,
    this.selectable = false,
  });

  final String label;
  final String? value;
  final IconData? icon;
  final bool selectable;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      color: context.colors.textStrong,
      fontSize: 14,
      fontWeight: FontWeight.w500,
    );
    final text = value ?? '—';
    final field = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(color: context.colors.textMuted, fontSize: 12),
        ),
        const SizedBox(height: 2),
        if (selectable)
          SelectableText(text, style: style)
        else
          Text(text, style: style),
      ],
    );
    if (icon == null) return field;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: context.colors.brandSurface,
            borderRadius: BorderRadius.circular(AppRadius.control),
          ),
          child: Icon(icon, size: 18, color: context.colors.brandInk),
        ),
        const SizedBox(width: 12),
        Expanded(child: field),
      ],
    );
  }
}

/// Rótulo sobre un campo de formulario.
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: TextStyle(
          color: context.colors.textPrimary,
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}

/// Botón principal que conserva su color y dice qué está haciendo.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.busy = false,
    this.busyLabel,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool busy;
  final String? busyLabel;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: busy ? null : onPressed,
        style: busy
            ? FilledButton.styleFrom(
                disabledBackgroundColor: context.colors.brand,
                disabledForegroundColor: AppColors.onBrand,
              )
            : null,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (busy) ...[
              const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.onBrand,
                ),
              ),
              const SizedBox(width: 10),
            ] else if (icon != null) ...[
              Icon(icon, size: 20),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(
                busy ? busyLabel ?? label : label,
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Estado vacío común: ícono gris, título y texto de ayuda.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: context.colors.border,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 28, color: context.colors.textMuted),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: context.colors.textMuted, fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }
}

/// Silueta de las tarjetas mientras cargan las visitas.
class VisitListSkeleton extends StatefulWidget {
  const VisitListSkeleton({super.key});

  @override
  State<VisitListSkeleton> createState() => _VisitListSkeletonState();
}

class _VisitListSkeletonState extends State<VisitListSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shimmer = AnimationController(
    vsync: this,
    duration: AppMotion.shimmer,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _shimmer.reset();
    } else if (!_shimmer.isAnimating) {
      _shimmer.repeat();
    }
  }

  @override
  void dispose() {
    _shimmer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Cargando visitas',
      liveRegion: true,
      child: Column(
        children: [
          for (var i = 0; i < 3; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: SurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Bone(_shimmer, width: 96, height: 14),
                    SizedBox(height: 14),
                    _Bone(_shimmer, width: 200, height: 18),
                    SizedBox(height: 12),
                    _Bone(_shimmer, width: 150, height: 12),
                    SizedBox(height: 18),
                    _Bone(_shimmer, width: double.infinity, height: 48),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Bone extends StatelessWidget {
  const _Bone(this.shimmer, {required this.width, required this.height});

  final Animation<double> shimmer;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final base = context.colors.border;
    final light = Color.lerp(base, context.colors.surface, .55)!;
    return AnimatedBuilder(
      animation: shimmer,
      builder: (context, _) {
        // El destello cruza de izquierda a derecha; en reposo queda fuera.
        final center = -2.4 + 4.8 * Curves.easeInOut.transform(shimmer.value);
        return Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment(center - 1, 0),
              end: Alignment(center + 1, 0),
              colors: [base, light, base],
            ),
            borderRadius: BorderRadius.circular(AppRadius.control),
          ),
        );
      },
    );
  }
}

/// Aviso que explica una condición; no es un error.
class InfoNotice extends StatelessWidget {
  const InfoNotice(
    this.message, {
    super.key,
    this.icon = Icons.schedule_rounded,
  });

  final String message;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final (ink, surface) = StatusTone.warning.of(context.colors);
    return FlowEntrance(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(AppRadius.control),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: ink),
            const SizedBox(width: 10),
            Expanded(
              child: Text(message, style: TextStyle(color: ink, fontSize: 14)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Espera breve dentro de una ventana.
class LoadingLine extends StatelessWidget {
  const LoadingLine(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const SizedBox.square(
          dimension: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 14))),
      ],
    );
  }
}

/// Pie de una ventana: Cancelar y la acción principal, del mismo ancho.
class DialogActions extends StatelessWidget {
  const DialogActions({
    super.key,
    required this.confirmLabel,
    required this.onConfirm,
    this.busy = false,
    this.busyLabel,
  });

  final String confirmLabel;
  final VoidCallback? onConfirm;
  final bool busy;
  final String? busyLabel;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: busy ? null : () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: PrimaryButton(
            label: confirmLabel,
            busy: busy,
            busyLabel: busyLabel,
            onPressed: onConfirm,
          ),
        ),
      ],
    );
  }
}

/// Logo de la app junto a su nombre: el pin blanco sobre el azul de marca,
/// igual que el ícono instalado en el teléfono.
class BrandTitle extends StatelessWidget {
  const BrandTitle({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: context.colors.brand,
            borderRadius: BorderRadius.circular(AppRadius.control),
          ),
          child: Image.asset(
            'assets/branding/core_visit_point.png',
            excludeFromSemantics: true,
          ),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            'Core Visit Point',
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: context.colors.textStrong,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}

/// Sube el contenido hasta el aviso recién mostrado, para que se vea.
void showNotice(GlobalKey key) {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (key.currentContext case final context? when context.mounted) {
      Scrollable.ensureVisible(
        context,
        duration: AppMotion.of(context, AppMotion.content),
        curve: AppMotion.enter,
      );
    }
  });
}

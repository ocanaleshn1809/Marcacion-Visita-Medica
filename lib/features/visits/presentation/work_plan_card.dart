import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/widgets/common.dart';
import '../domain/work_plan.dart';

/// Avance del día contra la meta que configuró el coordinador.
class WorkPlanCard extends StatelessWidget {
  const WorkPlanCard({super.key, required this.plan, required this.isWorkDay});

  final WorkPlan plan;
  final bool isWorkDay;

  String get _caption {
    final goal = plan.dailyGoal;
    if (goal == null) return 'Sin meta diaria configurada';
    if (!isWorkDay) return 'Hoy no es tu día laboral';
    if (plan.completedToday > goal) return '¡Superaste tu meta de hoy!';
    if (plan.isGoalReached) return '¡Meta del día cumplida!';
    final missing = goal - plan.completedToday;
    return missing == 1
        ? 'Te falta 1 visita para tu meta de hoy'
        : 'Te faltan $missing visitas para tu meta de hoy';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final goal = plan.dailyGoal;
    final done = plan.completedToday;
    final expired = plan.expiredThisMonth;
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Text(
                'Mi plan de hoy',
                style: TextStyle(
                  color: colors.textStrong,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                goal == null
                    ? (done == 1 ? '1 completada' : '$done completadas')
                    : '$done de $goal completadas',
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          if (goal != null) ...[
            const SizedBox(height: 10),
            ExcludeSemantics(
              // Se llena al entrar y avanza al completar una visita.
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: (done / goal).clamp(0.0, 1.0)),
                duration: AppMotion.of(context, AppMotion.brand),
                curve: AppMotion.enter,
                builder: (context, value, _) => LinearProgressIndicator(
                  value: value,
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(4),
                  color: plan.isGoalReached ? colors.success : colors.brand,
                  backgroundColor: colors.border,
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            _caption,
            style: TextStyle(color: colors.textSecondary, fontSize: 14),
          ),
          if (expired > 0) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: StatusPill(
                label: expired == 1
                    ? '1 visita vencida este mes'
                    : '$expired visitas vencidas este mes',
                tone: StatusTone.warning,
                icon: Icons.warning_amber_rounded,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

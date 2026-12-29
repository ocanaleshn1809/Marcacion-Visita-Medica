import 'visit_limits.dart';

/// Plan que su coordinador le configuró al visitador y cómo va hoy. Son los
/// mismos datos de «Mi plan de trabajo» en Interactive Core.
class WorkPlan {
  const WorkPlan({
    this.limits = const VisitLimits(),
    this.dailyGoal,
    this.completedToday = 0,
    this.expiredThisMonth = 0,
  });

  /// [visitHours] y [plan] como los entrega el servidor.
  factory WorkPlan.fromJson({
    required Map<String, dynamic> visitHours,
    required Map<String, dynamic> plan,
  }) {
    final config = plan['config'] as Map<String, dynamic>;
    final pending = plan['pending_visits'];
    final goal = _count(config['visits_per_day_target']);
    return WorkPlan(
      limits: VisitLimits.fromJson(visitHours: visitHours, config: config),
      dailyGoal: goal > 0 ? goal : null,
      completedToday: _count(plan['completed_today']),
      expiredThisMonth: pending is Map
          ? _count(pending['expired_this_month'])
          : 0,
    );
  }

  final VisitLimits limits;

  /// Visitas por día laboral; null si no tiene meta.
  final int? dailyGoal;
  final int completedToday;
  final int expiredThisMonth;

  bool get isGoalReached => dailyGoal != null && completedToday >= dailyGoal!;

  static int _count(dynamic value) => value is num ? value.toInt() : 0;
}

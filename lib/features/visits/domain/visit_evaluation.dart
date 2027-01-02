/// Razón de efectividad, con el nivel al que pertenece.
class EffectivenessReason {
  const EffectivenessReason({
    required this.id,
    required this.name,
    required this.levelId,
    required this.levelName,
  });

  final int id;
  final String name;
  final int levelId;
  final String levelName;
}

/// Lo que hace falta para completar una visita: su estado y nota actuales y
/// las opciones de la evaluación.
class CompletionForm {
  const CompletionForm({
    required this.visitStatus,
    required this.reasons,
    this.events = const {},
    this.eventId,
    this.currentNotes,
  });

  final String visitStatus;
  final String? currentNotes;
  final List<EffectivenessReason> reasons;

  /// Tipos de evento que se pueden haber realizado: id y nombre.
  final Map<int, String> events;

  /// Tipo de evento que la visita ya tenía. Lo normal es que no tenga: se
  /// elige al completarla.
  final int? eventId;

  bool get isPending => visitStatus.toLowerCase() == 'pendiente';

  /// Se completó en Interactive Core: solo falta cerrar la marcación.
  bool get isCompleted => visitStatus.toLowerCase() == 'completada';

  /// Niveles de efectividad, sin repetir y en el orden del servidor.
  Map<int, String> get levels => {
    for (final reason in reasons) reason.levelId: reason.levelName,
  };

  /// Texto que ya tenía la visita: se sigue editando al cerrarla, como en
  /// Interactive Core.
  String get closingComment => currentNotes?.trim() ?? '';
}

/// Evaluación que Interactive Core exige al completar una visita.
class VisitEvaluation {
  const VisitEvaluation({
    required this.eventId,
    required this.reasonId,
    required this.rating,
    required this.notes,
    this.comments = '',
  });

  /// Por debajo de esta calificación, el comentario es obligatorio.
  static const lowRating = 3;
  static const minComment = 10;
  static const maxComment = 500;

  /// El mismo límite del comentario de cierre en Interactive Core.
  static const maxClosingComment = 200;

  final int eventId;
  final int reasonId;
  final int rating;
  final String notes;
  final String comments;
}

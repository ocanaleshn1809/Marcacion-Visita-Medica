/// Nota con la que quedan en Interactive Core las visitas completadas aquí.
const mobileCompletionNote = 'Completado por medio de la aplicación móvil';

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

  String get notes => completionNotes(currentNotes);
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

  final int eventId;
  final int reasonId;
  final int rating;
  final String notes;
  final String comments;
}

/// Conserva la nota que ya tenía la visita y agrega la de la app, sin pasar
/// de los 300 caracteres que admite el servidor.
String completionNotes(String? current) {
  const maxLength = 300;
  final existing = current?.trim() ?? '';
  if (existing.isEmpty) return mobileCompletionNote;
  if (existing.contains(mobileCompletionNote)) return existing;
  const suffix = '\n$mobileCompletionNote';
  final room = maxLength - suffix.length;
  final kept = existing.length > room
      ? existing.substring(0, room).trimRight()
      : existing;
  return '$kept$suffix';
}

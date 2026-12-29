/// Actividad sin médico: congreso, permiso, vacaciones, revisión de boletas…
/// El servidor la da por registrada al crearla: no se marca ni se reagenda.
class SpecialEvent {
  const SpecialEvent({this.typeName});

  final String? typeName;
}

/// Lo que solo se consulta al abrir el evento.
class SpecialEventDetails {
  const SpecialEventDetails({
    required this.appliesToKpi,
    this.notes,
    this.ballotDescription,
    this.attachment,
  });

  factory SpecialEventDetails.fromJson(Map<String, dynamic> json) {
    final ballot = json['ballot_review_detail'];
    final file = json['event_attachment_info'];
    final hasBallotFile = json['ballot_review_has_file'] == true;
    return SpecialEventDetails(
      appliesToKpi: json['applies_to_kpi'] == true,
      notes: _text(json['notes']),
      ballotDescription: ballot is Map
          ? _text(ballot['ballot_description'])
          : null,
      attachment: file is Map
          ? _text(file['original_filename'])
          : (hasBallotFile ? 'Archivo de boletas cargado' : null),
    );
  }

  final bool appliesToKpi;
  final String? notes;
  final String? ballotDescription;
  final String? attachment;

  static String? _text(dynamic value) {
    if (value is! String || value.trim().isEmpty) return null;
    return value.trim();
  }
}

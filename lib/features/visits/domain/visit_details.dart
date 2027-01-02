/// Cambio de médico que hizo el coordinador en una visita ya programada.
class DoctorChange {
  const DoctorChange({
    this.previousDoctor,
    this.reason,
    this.changedBy,
    this.changedAt,
  });

  static DoctorChange? fromJson(dynamic json) => json is Map
      ? DoctorChange(
          previousDoctor: _text(json['previous_doctor_name']),
          reason: _text(json['reason']),
          changedBy: _text(json['changed_by']),
          changedAt: DateTime.tryParse('${json['changed_at']}'),
        )
      : null;

  final String? previousDoctor;
  final String? reason;
  final String? changedBy;
  final DateTime? changedAt;
}

/// Dónde se completó la visita.
enum CompletionSource {
  app('Aplicación móvil'),
  web('Portal web');

  const CompletionSource(this.label);

  final String label;
}

/// Lo que solo se consulta al abrir una visita: cómo contactar y llegar.
class VisitDetails {
  const VisitDetails({
    this.phone,
    this.secretaries = const [],
    this.clinicName,
    this.clinicAddress,
    this.specialtyName,
    this.doctorChange,
    this.notes,
    this.completionSource,
  });

  factory VisitDetails.fromJson(Map<String, dynamic> json) {
    final doctor = json['doctor'];
    final clinic = json['clinic'];
    final specialty = json['specialty'];
    final secretaries = doctor is Map ? doctor['secretaries'] : null;
    return VisitDetails(
      phone: doctor is Map ? _text(doctor['phone']) : null,
      secretaries: [
        if (secretaries is List)
          for (final secretary in secretaries.whereType<Map>())
            ?_text(secretary['full_name']),
      ],
      clinicName: clinic is Map ? _text(clinic['name']) : null,
      clinicAddress: clinic is Map ? _text(clinic['address']) : null,
      specialtyName: specialty is Map ? _text(specialty['name']) : null,
      doctorChange: DoctorChange.fromJson(json['doctor_change_summary']),
      notes: _text(json['notes']),
      completionSource: switch (json['completion_source']) {
        'APP' => CompletionSource.app,
        'WEB' => CompletionSource.web,
        _ => null,
      },
    );
  }

  final String? phone;
  final List<String> secretaries;
  final String? clinicName;
  final String? clinicAddress;
  final String? specialtyName;
  final DoctorChange? doctorChange;

  /// En una visita completada es su comentario de cierre, se haya completado
  /// aquí o en Interactive Core.
  final String? notes;

  /// Null si no está completada o el servidor todavía no lo informa.
  final CompletionSource? completionSource;

  /// Para marcar en el teléfono; null si no hay un número que marcar.
  Uri? get callUri {
    final number = phone?.replaceAll(RegExp(r'[^\d+]'), '') ?? '';
    return number.contains(RegExp(r'\d'))
        ? Uri(scheme: 'tel', path: number)
        : null;
  }

  /// Búsqueda de la clínica en el mapa: Interactive Core no guarda sus
  /// coordenadas.
  Uri? get mapUri {
    final place = [?clinicName, ?clinicAddress].join(', ');
    return place.isEmpty
        ? null
        : Uri.https('www.google.com', '/maps/search/', {
            'api': '1',
            'query': place,
          });
  }
}

String? _text(dynamic value) {
  if (value is! String || value.trim().isEmpty) return null;
  return value.trim();
}

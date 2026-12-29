import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../../core/config/app_config.dart';
import '../domain/medical_visit.dart';
import '../domain/special_event.dart';
import '../domain/tracking_models.dart';
import '../domain/visit_details.dart';
import '../domain/visit_evaluation.dart';
import 'visit_api.dart';

abstract interface class TrackingGateway {
  Future<TrackingSession> startTracking({
    required String accessToken,
    required int visitId,
    required String sessionUuid,
    required String pointUuid,
    required DateTime capturedAt,
    required GeoPoint location,
    required String deviceIdentifier,
  });

  Future<TrackingSession> finishTracking({
    required String accessToken,
    required int visitId,
    required String sessionUuid,
    required String pointUuid,
    required DateTime capturedAt,
    required GeoPoint location,
    required String status,
  });

  Future<TrackingSession> getTracking({
    required String accessToken,
    required int visitId,
  });

  /// Estado y nota actuales de la visita, y las opciones de efectividad.
  Future<CompletionForm> getCompletionForm({
    required String accessToken,
    required int visitId,
  });

  Future<SpecialEventDetails> getEventDetails({
    required String accessToken,
    required int visitId,
  });

  /// Datos de contacto y de la clínica de una visita.
  Future<VisitDetails> getVisitDetails({
    required String accessToken,
    required int visitId,
  });

  /// Completa la visita y cierra su marcación en la misma operación.
  Future<void> completeVisit({
    required String accessToken,
    required int visitId,
    required DateTime startedAt,
    required DateTime finishedAt,
    required TrackingCheckOut checkOut,
    required VisitEvaluation evaluation,
  });

  /// [checkOut] solo va si la visita ya se había iniciado.
  Future<void> rescheduleVisit({
    required String accessToken,
    required int visitId,
    required RescheduleRequest request,
    TrackingCheckOut? checkOut,
  });
}

class TrackingApi implements TrackingGateway {
  TrackingApi({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      _baseUrl = (baseUrl ?? AppConfig.apiBaseUrl).replaceAll(
        RegExp(r'/$'),
        '',
      );

  final http.Client _client;
  final String _baseUrl;

  @override
  Future<TrackingSession> startTracking({
    required String accessToken,
    required int visitId,
    required String sessionUuid,
    required String pointUuid,
    required DateTime capturedAt,
    required GeoPoint location,
    required String deviceIdentifier,
  }) async {
    final response = await _post(
      '$_baseUrl/medical-visits/$visitId/tracking/start',
      accessToken,
      {
        'session_uuid': sessionUuid,
        'captured_at_device': iso8601WithOffset(capturedAt),
        'location': location.toTrackingJson(pointUuid: pointUuid),
        'device_identifier': deviceIdentifier,
        'app_version': AppConfig.appVersion,
      },
    );
    return _trackingSession(response);
  }

  @override
  Future<TrackingSession> finishTracking({
    required String accessToken,
    required int visitId,
    required String sessionUuid,
    required String pointUuid,
    required DateTime capturedAt,
    required GeoPoint location,
    required String status,
  }) async {
    final response = await _post(
      '$_baseUrl/medical-visits/$visitId/tracking/finish',
      accessToken,
      {
        'session_uuid': sessionUuid,
        'status': status,
        'captured_at_device': iso8601WithOffset(capturedAt),
        'location': location.toTrackingJson(pointUuid: pointUuid),
      },
    );
    return _trackingSession(response);
  }

  @override
  Future<TrackingSession> getTracking({
    required String accessToken,
    required int visitId,
  }) async {
    try {
      final response = await _client
          .get(
            Uri.parse('$_baseUrl/medical-visits/$visitId/tracking'),
            headers: _headers(accessToken),
          )
          .timeout(const Duration(seconds: 20));
      _debugLog('GET tracking/$visitId -> HTTP ${response.statusCode}');
      return _trackingSession(_decodeResponse(response));
    } on VisitException {
      rethrow;
    } catch (error) {
      _debugLog('GET tracking sin respuesta: ${error.runtimeType}');
      throw const VisitException(
        'No se pudo consultar el tracking de la visita.',
      );
    }
  }

  @override
  Future<CompletionForm> getCompletionForm({
    required String accessToken,
    required int visitId,
  }) async {
    final responses = await Future.wait([
      _send('GET', '$_baseUrl/medical-visit/$visitId', accessToken),
      _send('POST', '$_baseUrl/effectiveness', accessToken, const {}),
      _send('POST', '$_baseUrl/events-medical-visit', accessToken, const {
        'type': 'VISIT',
      }),
    ]);
    final [visit, options, eventOptions] = responses;
    final reasons = <EffectivenessReason>[];
    for (final item in options['results'] as List<dynamic>? ?? const []) {
      if (item case {
        'id': final int id,
        'name': final String name,
        'type_effectiveness': {
          'id': final int levelId,
          'name_type': final String levelName,
        },
      }) {
        reasons.add(
          EffectivenessReason(
            id: id,
            name: name,
            levelId: levelId,
            levelName: levelName,
          ),
        );
      }
    }
    final events = <int, String>{
      for (final item in eventOptions['results'] as List<dynamic>? ?? const [])
        if (item case {'id': final int id, 'event': final String name})
          id: name,
    };
    if (reasons.isEmpty || events.isEmpty) {
      throw const VisitException(
        'No hay opciones para evaluar la visita. Avisa a tu coordinador.',
      );
    }
    reasons.sort((a, b) => a.levelId.compareTo(b.levelId));
    return CompletionForm(
      visitStatus: visit['status']?.toString() ?? '',
      currentNotes: visit['notes'] as String?,
      reasons: reasons,
      events: events,
      eventId: switch (visit['event']) {
        {'id': final int id} when events.containsKey(id) => id,
        _ => null,
      },
    );
  }

  @override
  Future<SpecialEventDetails> getEventDetails({
    required String accessToken,
    required int visitId,
  }) async => SpecialEventDetails.fromJson(
    await _send('GET', '$_baseUrl/medical-visit/$visitId', accessToken),
  );

  @override
  Future<VisitDetails> getVisitDetails({
    required String accessToken,
    required int visitId,
  }) async => VisitDetails.fromJson(
    await _send('GET', '$_baseUrl/medical-visit/$visitId', accessToken),
  );

  @override
  Future<void> completeVisit({
    required String accessToken,
    required int visitId,
    required DateTime startedAt,
    required DateTime finishedAt,
    required TrackingCheckOut checkOut,
    required VisitEvaluation evaluation,
  }) async {
    await _send(
      'PATCH',
      '$_baseUrl/medical-visit/update/$visitId',
      accessToken,
      {
        'status': 'Completada',
        'start_date_real': iso8601WithOffset(startedAt),
        'end_date_real': iso8601WithOffset(finishedAt),
        'event': evaluation.eventId,
        'effectiveness': evaluation.reasonId,
        'notes': evaluation.notes,
        'doctor_evaluation': {
          'rating': evaluation.rating,
          'comments': evaluation.comments,
        },
        'tracking': _checkOutJson(checkOut),
      },
    );
  }

  @override
  Future<void> rescheduleVisit({
    required String accessToken,
    required int visitId,
    required RescheduleRequest request,
    TrackingCheckOut? checkOut,
  }) async {
    await _post('$_baseUrl/medical-visits/reschedule/$visitId', accessToken, {
      'rescheduled_reason': request.reason,
      'start_date_plan': iso8601WithOffset(request.plannedStart),
      'end_date_plan': iso8601WithOffset(request.plannedEnd),
      if (checkOut != null) 'tracking': _checkOutJson(checkOut),
    });
  }

  Map<String, dynamic> _checkOutJson(TrackingCheckOut checkOut) => {
    'session_uuid': checkOut.sessionUuid,
    'captured_at_device': iso8601WithOffset(checkOut.capturedAt),
    'location': checkOut.location.toTrackingJson(pointUuid: checkOut.pointUuid),
  };

  Future<Map<String, dynamic>> _post(
    String url,
    String accessToken,
    Map<String, dynamic> body,
  ) => _send('POST', url, accessToken, body);

  Future<Map<String, dynamic>> _send(
    String method,
    String url,
    String accessToken, [
    Map<String, dynamic>? body,
  ]) async {
    try {
      final request = http.Request(method, Uri.parse(url))
        ..headers.addAll(_headers(accessToken));
      if (body != null) request.body = jsonEncode(body);
      final response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 20));
      _debugLog('$method ${request.url.path} -> HTTP ${response.statusCode}');
      return _decodeResponse(response);
    } on VisitException {
      rethrow;
    } catch (error) {
      _debugLog('$method sin respuesta: ${error.runtimeType}');
      throw const VisitException(
        'No se pudo conectar con el servidor. Revisa tu conexión e intenta de nuevo.',
      );
    }
  }

  Map<String, String> _headers(String token) => {
    'Accept': 'application/json',
    'Content-Type': 'application/json',
    'Authorization': 'Bearer $token',
  };

  Map<String, dynamic> _decodeResponse(http.Response response) {
    if (response.statusCode == 401) {
      throw const VisitException(sessionExpiredMessage);
    }
    dynamic decoded;
    try {
      decoded = jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      decoded = <String, dynamic>{};
    }
    final body = decoded is Map<String, dynamic>
        ? decoded
        : <String, dynamic>{};
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final errors = body['errors'];
      final error = body['error'];
      if (_containsLocationError(error) || _containsLocationError(errors)) {
        throw const VisitException(
          'El servidor rechazó los datos GPS. Intenta capturar la ubicación nuevamente.',
        );
      }
      throw VisitException(
        _message(error) ??
            _message(body['detail']) ??
            _message(errors) ??
            'No fue posible guardar los datos de la visita.',
      );
    }
    return body;
  }

  /// Primer texto legible del error. El servidor a veces lo manda dentro de
  /// una lista o como «[ErrorDetail(string='…', code='invalid')]».
  String? _message(dynamic value) {
    if (value is Map) {
      return value.isEmpty ? null : _message(value.values.first);
    }
    if (value is List) return value.isEmpty ? null : _message(value.first);
    final text = value?.toString().trim() ?? '';
    if (text.isEmpty) return null;
    final detail = RegExp(
      r"""ErrorDetail\(string=(['"])(.*?)\1, code=""",
      dotAll: true,
    ).firstMatch(text);
    return detail?.group(2) ?? text;
  }

  bool _containsLocationError(dynamic value) {
    if (value is Map) {
      return value.keys.any((key) => key.toString() == 'location') ||
          value.values.any(_containsLocationError);
    }
    if (value is Iterable) return value.any(_containsLocationError);
    final text = value?.toString().toLowerCase() ?? '';
    return text.contains('latitude') ||
        text.contains('longitude') ||
        text.contains('accuracy_meters') ||
        text.contains('altitude_meters');
  }

  TrackingSession _trackingSession(Map<String, dynamic> body) {
    final raw = body['tracking_session'];
    if (raw is! Map<String, dynamic>) {
      throw const VisitException(
        'El servidor no devolvió la sesión de tracking esperada.',
      );
    }
    return TrackingSession.fromJson(raw);
  }

  void _debugLog(String message) {
    if (kDebugMode) debugPrint('[Mercurius/Tracking] $message');
  }
}

String iso8601WithOffset(DateTime value) {
  final local = value.toLocal();
  final offset = local.timeZoneOffset;
  final sign = offset.isNegative ? '-' : '+';
  final absolute = offset.abs();
  final hours = absolute.inHours.toString().padLeft(2, '0');
  final minutes = (absolute.inMinutes % 60).toString().padLeft(2, '0');
  return '${local.toIso8601String()}$sign$hours:$minutes';
}

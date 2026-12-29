import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mercurius/features/visits/data/tracking_api.dart';
import 'package:mercurius/features/visits/data/visit_api.dart';
import 'package:mercurius/features/visits/domain/medical_visit.dart';
import 'package:mercurius/features/visits/domain/tracking_models.dart';
import 'package:mercurius/features/visits/domain/visit_evaluation.dart';

http.Response _json(Object body, [int status = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(body)), status);

TrackingApi _api(MockClientHandler handler) =>
    TrackingApi(client: MockClient(handler), baseUrl: 'https://example.test');

void main() {
  final checkOut = TrackingCheckOut(
    sessionUuid: 'sesion',
    pointUuid: 'punto',
    capturedAt: DateTime(2026, 12, 29, 10, 30),
    location: const GeoPoint(latitude: 14, longitude: -87, accuracy: 8),
  );
  final request = RescheduleRequest(
    reason: 'El médico no estaba',
    plannedStart: DateTime(2027, 1, 5, 9),
    plannedEnd: DateTime(2027, 1, 5, 9, 30),
  );

  test('completa la visita y cierra la marcación en un solo envío', () async {
    late http.Request sent;
    await _api((request) async {
      sent = request;
      return _json({'success': true});
    }).completeVisit(
      accessToken: 't',
      visitId: 152,
      startedAt: DateTime(2026, 12, 29, 10),
      finishedAt: checkOut.capturedAt,
      checkOut: checkOut,
      evaluation: const VisitEvaluation(
        eventId: 5,
        reasonId: 2,
        rating: 4,
        notes: mobileCompletionNote,
      ),
    );

    expect(sent.method, 'PATCH');
    expect(sent.url.path, '/medical-visit/update/152');
    final body = jsonDecode(sent.body) as Map<String, dynamic>;
    expect(body['status'], 'Completada');
    expect(body['event'], 5);
    expect(body['effectiveness'], 2);
    expect(body['notes'], mobileCompletionNote);
    expect(body['doctor_evaluation'], {'rating': 4, 'comments': ''});
    expect(body['start_date_real'], startsWith('2026-12-29T10:00'));
    expect(body['end_date_real'], startsWith('2026-12-29T10:30'));
    expect((body['tracking'] as Map)['session_uuid'], 'sesion');
  });

  test('reagendar sin iniciar no envía la marcación', () async {
    late Map<String, dynamic> body;
    final api = _api((request) async {
      body = jsonDecode(request.body) as Map<String, dynamic>;
      return _json({'id': 200}, 201);
    });

    await api.rescheduleVisit(accessToken: 't', visitId: 1, request: request);
    expect(body.containsKey('tracking'), isFalse);

    await api.rescheduleVisit(
      accessToken: 't',
      visitId: 1,
      request: request,
      checkOut: checkOut,
    );
    expect(body.containsKey('tracking'), isTrue);
  });

  test('muestra limpio el motivo por el que no se puede reagendar', () async {
    final api = _api(
      (_) async => _json({
        'error':
            "[ErrorDetail(string='No se puede reagendar más de 3 veces', code='invalid')]",
      }, 400),
    );

    await expectLater(
      api.rescheduleVisit(accessToken: 't', visitId: 1, request: request),
      throwsA(
        isA<VisitException>().having(
          (error) => error.message,
          'message',
          'No se puede reagendar más de 3 veces',
        ),
      ),
    );
  });

  test('lee los detalles de un evento con su boleta', () async {
    final details = await _api(
      (request) async => _json({
        'id': 90,
        'notes': '  ',
        'applies_to_kpi': true,
        'ballot_review_detail': {'ballot_description': 'Boletas de diciembre'},
        'ballot_review_has_file': true,
        'event_attachment_info': null,
      }),
    ).getEventDetails(accessToken: 't', visitId: 90);

    expect(details.appliesToKpi, isTrue);
    expect(details.notes, isNull);
    expect(details.ballotDescription, 'Boletas de diciembre');
    expect(details.attachment, 'Archivo de boletas cargado');
  });

  test('prepara la evaluación con las opciones del servidor', () async {
    final form = await _api(
      (request) async => switch (request.url.path) {
        '/events-medical-visit' => _json({
          'results': [
            {'id': 5, 'event': 'Entrega de material promocional'},
          ],
        }),
        '/effectiveness' => _json({
          'results': [
            {
              'id': 15,
              'name': 'No hay contacto real',
              'type_effectiveness': {'id': 3, 'name_type': 'No efectivo'},
            },
            {
              'id': 1,
              'name': 'Hubo tiempo de calidad',
              'type_effectiveness': {'id': 1, 'name_type': 'Efectivo'},
            },
          ],
        }),
        _ => _json({
          'status': 'Pendiente',
          'notes': 'Llevar muestras',
          'event': null,
        }),
      },
    ).getCompletionForm(accessToken: 't', visitId: 1);

    expect(form.levels, {1: 'Efectivo', 3: 'No efectivo'});
    expect(form.events, {5: 'Entrega de material promocional'});
    expect(form.eventId, isNull);
    expect(form.isPending, isTrue);
    expect(form.notes, 'Llevar muestras\n$mobileCompletionNote');
  });
}

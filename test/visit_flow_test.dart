import 'dart:async';

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mercurius/features/auth/domain/session_identity.dart';
import 'package:mercurius/features/visits/data/location_service.dart';
import 'package:mercurius/features/visits/data/tracking_api.dart';
import 'package:mercurius/features/visits/data/tracking_store.dart';
import 'package:mercurius/features/visits/data/visit_api.dart';
import 'package:mercurius/features/visits/domain/medical_visit.dart';
import 'package:mercurius/features/visits/domain/special_event.dart';
import 'package:mercurius/features/visits/domain/tracking_models.dart';
import 'package:mercurius/features/visits/domain/visit_evaluation.dart';
import 'package:mercurius/features/visits/domain/visit_details.dart';
import 'package:mercurius/features/visits/domain/work_plan.dart';
import 'package:mercurius/features/visits/presentation/visit_controller.dart';

void main() {
  test('obtiene el nombre del visitador desde el JWT', () {
    final payload = base64Url
        .encode(
          utf8.encode(
            jsonEncode({'user_id': 34, 'full_name': 'Carlos Rivera'}),
          ),
        )
        .replaceAll('=', '');

    final identity = SessionIdentity.fromToken('header.$payload.signature');

    expect(identity.userId, 34);
    expect(identity.displayName, 'Carlos Rivera');
  });

  test('interpreta una visita del calendario', () {
    final visit = MedicalVisit.fromJson({
      'id': 152,
      'doctor': {'name1': 'Ana', 'last_name1': 'López'},
      'user': {'id': 34, 'full_name': 'Carlos Rivera'},
      'clinic': {'id': 22, 'name': 'Clínica Centro'},
      'start_date_plan': '2026-09-10T09:00:00-06:00',
      'end_date_plan': '2026-09-10T09:30:00-06:00',
      'status': 'Pendiente',
    });

    expect(visit.doctorName, 'Ana López');
    expect(visit.clinicName, 'Clínica Centro');
    expect(visit.canStart, isTrue);
  });

  test('inicia y completa una visita con su evaluación y GPS', () async {
    final visit = pendingVisit;
    final tracking = FakeTrackingGateway();
    final controller = VisitController(
      gateway: FakeVisitGateway([visit]),
      trackingGateway: tracking,
      trackingStore: FakeTrackingStore(),
      locationGateway: FakeLocationGateway(),
      accessToken: 'token',
      userId: 34,
    );

    await controller.loadVisits();
    expect(controller.visits, hasLength(1));

    expect(await controller.startVisit(visit), isTrue);
    expect(controller.activeVisit?.startLocation.latitude, 14.0723);

    final summary = await controller.finishVisit(evaluation);
    expect(summary, isNotNull);
    expect(summary!.visit.id, 152);
    expect(summary.endLocation.longitude, -87.1921);
    expect(controller.activeVisit, isNull);
    expect(controller.visits.single.status, 'Completada');
    expect(tracking.completed, evaluation);
  });

  test(
    'si la respuesta se perdió pero quedó guardada, la da por hecha',
    () async {
      final tracking = FakeTrackingGateway()
        ..failure = const VisitException('Sin conexión')
        ..closedStatus = 'COMPLETED';
      final controller = await _activeController(tracking);

      expect(await controller.finishVisit(evaluation), isNotNull);
      expect(controller.activeVisit, isNull);
      expect(controller.errorMessage, isNull);
    },
  );

  test('si el servidor la rechaza, la visita sigue en curso', () async {
    final tracking = FakeTrackingGateway()
      ..failure = const VisitException('Fuera del horario de visitas');
    final controller = await _activeController(tracking);

    expect(await controller.finishVisit(evaluation), isNull);
    expect(controller.activeVisit, isNotNull);
    expect(controller.takeError(), 'Fuera del horario de visitas');
  });

  test('reagenda sin iniciar y sin registrar ubicación', () async {
    final tracking = FakeTrackingGateway();
    final controller = VisitController(
      gateway: FakeVisitGateway([pendingVisit]),
      trackingGateway: tracking,
      trackingStore: FakeTrackingStore(),
      locationGateway: NoLocationGateway(),
      accessToken: 'token',
      userId: 34,
    );
    await controller.loadVisits();

    expect(await controller.rescheduleVisit(pendingVisit, _request), isTrue);
    expect(tracking.rescheduled, _request);
    expect(tracking.rescheduleCheckOut, isNull);
  });

  test('reagendar una visita en curso cierra su marcación', () async {
    final tracking = FakeTrackingGateway();
    final controller = await _activeController(tracking);

    expect(await controller.rescheduleVisit(pendingVisit, _request), isTrue);
    expect(tracking.rescheduleCheckOut, isNotNull);
    expect(controller.activeVisit, isNull);
  });

  test('separa las visitas por día y solo deja iniciar las de hoy', () async {
    final tomorrow = visitIn(1, id: 2);
    final gateway = FakeVisitGateway([pendingVisit, tomorrow]);
    final controller = VisitController(
      gateway: gateway,
      trackingGateway: FakeTrackingGateway(),
      trackingStore: FakeTrackingStore(),
      locationGateway: FakeLocationGateway(),
      accessToken: 'token',
      userId: 34,
    );
    await controller.loadVisits();

    expect(controller.days, hasLength(7));
    expect(controller.days.first.weekday, DateTime.monday);
    expect(controller.days, contains(controller.today));
    expect(gateway.start, controller.days.first);
    expect(gateway.end, controller.days.last);
    expect(controller.visitsOn(controller.today), [pendingVisit]);
    expect(controller.visitsOn(tomorrow.plannedStart!), [tomorrow]);
    expect(await controller.startVisit(tomorrow), isFalse);
    expect(await controller.startVisit(pendingVisit), isTrue);
  });

  test('se puede ver cualquier semana y volver a cargarla', () async {
    final old = visitIn(-40, id: 3);
    final gateway = FakeVisitGateway([pendingVisit, old]);
    final controller = VisitController(
      gateway: gateway,
      trackingGateway: FakeTrackingGateway(),
      trackingStore: FakeTrackingStore(),
      locationGateway: FakeLocationGateway(),
      accessToken: 'token',
      userId: 34,
    );
    await controller.loadVisits();
    expect(gateway.requests, 1);

    // Otro día de la misma semana no vuelve a pedir nada.
    await controller.selectDay(
      controller.days.firstWhere((day) => day != controller.today),
    );
    expect(gateway.requests, 1);

    // Otra semana se pide junto con las visitas de hoy.
    await controller.selectDay(old.plannedStart!);
    expect(gateway.requests, 3);
    expect(controller.isPastSelected, isTrue);
    expect(controller.visitsOn(controller.selectedDay), [old]);
    expect(controller.visits, contains(pendingVisit));
    expect(await controller.startVisit(old), isFalse);

    final day = controller.selectedDay;
    await controller.moveWeek(-1);
    expect(controller.selectedDay, DateTime(day.year, day.month, day.day - 7));
    await controller.moveWeek(60);
    expect(controller.isPastSelected, isFalse);
  });

  test('al cambiar de semana seguido gana la última', () async {
    final gateway = FakeVisitGateway([pendingVisit]);
    final controller = VisitController(
      gateway: gateway,
      trackingGateway: FakeTrackingGateway(),
      trackingStore: FakeTrackingStore(),
      locationGateway: FakeLocationGateway(),
      accessToken: 'token',
      userId: 34,
    );
    await controller.loadVisits();
    final slow = Completer<void>();
    gateway.wait = slow.future;
    final first = controller.moveWeek(1);
    gateway.wait = null;
    await controller.moveWeek(1);
    expect(controller.isLoading, isFalse);
    gateway.visits.add(visitIn(0, id: 9));
    slow.complete();
    await first;
    expect(controller.visits, [pendingVisit]);
    expect(controller.isLoading, isFalse);
  });

  test('si falla otra semana, tocar un día la vuelve a pedir', () async {
    final gateway = FakeVisitGateway([pendingVisit]);
    final controller = VisitController(
      gateway: gateway,
      trackingGateway: FakeTrackingGateway(),
      trackingStore: FakeTrackingStore(),
      locationGateway: FakeLocationGateway(),
      accessToken: 'token',
      userId: 34,
    );
    await controller.loadVisits();
    gateway.fails = true;
    await controller.moveWeek(1);
    expect(controller.errorMessage, 'Sin conexión');
    gateway.fails = false;
    await controller.selectDay(
      controller.days.firstWhere((day) => day != controller.selectedDay),
    );
    expect(controller.errorMessage, isNull);
  });

  test('la visita en curso aparece aunque se vea otra semana', () async {
    final tracking = FakeTrackingGateway();
    final controller = await _activeController(tracking);
    tracking.closedStatus = 'IN_PROGRESS';
    await controller.loadVisits(day: DateTime(2030, 1, 9));
    expect(controller.activeVisit?.visit.id, pendingVisit.id);
  });

  test('la nota de la app conserva la que ya tenía la visita', () {
    expect(completionNotes(null), mobileCompletionNote);
    expect(
      completionNotes('Llevar muestras'),
      'Llevar muestras\n$mobileCompletionNote',
    );
    final again = completionNotes('Llevar muestras');
    expect(completionNotes(again), again);
    final long = completionNotes('a' * 300);
    expect(long.length, 300);
    expect(long, endsWith(mobileCompletionNote));
  });

  test('serializa la ubicación completa para tracking', () {
    const point = GeoPoint(
      latitude: 14.081527418245,
      longitude: -87.179143912345,
      accuracy: 16.2387,
      altitude: 960.127,
      speed: 0.567,
      heading: 180.555,
      locationSource: 'GPS',
      isMocked: false,
    );

    final json = point.toTrackingJson(pointUuid: 'point');

    expect(json['point_uuid'], 'point');
    expect(json['latitude'], 14.081527);
    expect(json['longitude'], -87.179144);
    expect(json['accuracy_meters'], 16.24);
    expect(json['altitude_meters'], 960.13);
    expect(json['speed_mps'], 0.57);
    expect(json['heading_degrees'], 180.56);
  });

  test('no restaura como activa una sesión que el backend rechazó', () async {
    final visit = MedicalVisit.fromJson({
      'id': 152,
      'doctor': {'full_name': 'Dra. Ana López'},
      'status': 'Pendiente',
    });
    final store = FakeTrackingStore()
      ..pending = PendingTrackingSession(
        visitId: 152,
        sessionUuid: 'session-rejected',
        checkInPointUuid: 'point-rejected',
        startedAt: DateTime(2026, 9, 11, 8),
        startLocation: const GeoPoint(
          latitude: 14.081527,
          longitude: -87.179144,
          accuracy: 16,
        ),
      );
    final controller = VisitController(
      gateway: FakeVisitGateway([visit]),
      trackingGateway: FakeTrackingGateway(),
      trackingStore: store,
      locationGateway: FakeLocationGateway(),
      accessToken: 'token',
      userId: 34,
    );

    await controller.loadVisits();

    expect(controller.activeVisit, isNull);
  });

  test('incluye el desfase horario en fechas enviadas al backend', () {
    final encoded = iso8601WithOffset(DateTime.now());
    expect(encoded, matches(RegExp(r'(Z|[+-]\d\d:\d\d)$')));
  });
}

const evaluation = VisitEvaluation(
  eventId: 1,
  reasonId: 2,
  rating: 4,
  notes: mobileCompletionNote,
);

MedicalVisit visitIn(int days, {int id = 152, String doctor = 'Ana López'}) {
  final now = DateTime.now();
  final start = DateTime(now.year, now.month, now.day + days, 9);
  return MedicalVisit(
    id: id,
    doctorName: doctor,
    visitorName: 'Carlos Rivera',
    status: 'Pendiente',
    plannedStart: start,
    plannedEnd: start.add(const Duration(minutes: 30)),
  );
}

final pendingVisit = visitIn(0);

final _request = RescheduleRequest(
  reason: 'El médico no estaba',
  plannedStart: DateTime(2027, 1, 5, 9),
  plannedEnd: DateTime(2027, 1, 5, 9, 30),
);

Future<VisitController> _activeController(TrackingGateway tracking) async {
  final controller = VisitController(
    gateway: FakeVisitGateway([pendingVisit]),
    trackingGateway: tracking,
    trackingStore: FakeTrackingStore(),
    locationGateway: FakeLocationGateway(),
    accessToken: 'token',
    userId: 34,
  );
  await controller.loadVisits();
  await controller.startVisit(pendingVisit);
  return controller;
}

class NoLocationGateway implements LocationGateway {
  @override
  Future<GeoPoint> currentLocation() =>
      throw const LocationException('Activa la ubicación del teléfono.');
}

class FakeVisitGateway implements VisitGateway {
  FakeVisitGateway(this.visits);

  final List<MedicalVisit> visits;
  int requests = 0;
  bool fails = false;
  Future<void>? wait;
  DateTime? start;
  DateTime? end;
  WorkPlan? plan = const WorkPlan();

  @override
  Future<WorkPlan> getPlan({required String accessToken}) async =>
      plan ?? (throw const VisitException('Sin conexión'));

  @override
  Future<List<MedicalVisit>> getVisits({
    required String accessToken,
    required DateTime start,
    required DateTime end,
  }) async {
    this.start = start;
    this.end = end;
    requests++;
    if (wait case final wait?) await wait;
    if (fails) throw const VisitException('Sin conexión');
    return visits;
  }
}

class FakeLocationGateway implements LocationGateway {
  @override
  Future<GeoPoint> currentLocation() async =>
      const GeoPoint(latitude: 14.0723, longitude: -87.1921, accuracy: 8);
}

class FakeTrackingGateway implements TrackingGateway {
  CompletionForm form = const CompletionForm(
    visitStatus: 'Pendiente',
    events: {
      1: 'Evaluación de interés por parte del médico',
      2: 'Evaluación de interés por parte de la secretaria',
      3: 'Entrega de regalos',
      4: 'Entrega de Epockets',
      5: 'Entrega de material promocional',
    },
    reasons: [
      EffectivenessReason(
        id: 1,
        name: 'Hubo tiempo de calidad',
        levelId: 1,
        levelName: 'Efectivo',
      ),
      EffectivenessReason(
        id: 2,
        name: 'Se logró el objetivo',
        levelId: 1,
        levelName: 'Efectivo',
      ),
      EffectivenessReason(
        id: 8,
        name: 'Médico necesita tiempo para evaluar',
        levelId: 2,
        levelName: 'Visita realizada, resultado pendiente',
      ),
      EffectivenessReason(
        id: 15,
        name: 'No hay contacto real',
        levelId: 3,
        levelName: 'No efectivo',
      ),
    ],
  );

  /// Si se define, completar y reagendar fallan con este error.
  VisitException? failure;

  /// Estado en que el servidor dice tener la marcación.
  String? closedStatus;

  VisitDetails details = const VisitDetails();

  @override
  Future<VisitDetails> getVisitDetails({
    required String accessToken,
    required int visitId,
  }) async {
    if (failure case final failure?) throw failure;
    return details;
  }

  String? _sessionUuid;
  VisitEvaluation? completed;
  RescheduleRequest? rescheduled;
  TrackingCheckOut? rescheduleCheckOut;

  @override
  Future<CompletionForm> getCompletionForm({
    required String accessToken,
    required int visitId,
  }) async => form;

  @override
  Future<SpecialEventDetails> getEventDetails({
    required String accessToken,
    required int visitId,
  }) async {
    if (failure case final failure?) throw failure;
    return const SpecialEventDetails(
      appliesToKpi: true,
      notes: 'Llevar material de la marca.',
    );
  }

  @override
  Future<void> completeVisit({
    required String accessToken,
    required int visitId,
    required DateTime startedAt,
    required DateTime finishedAt,
    required TrackingCheckOut checkOut,
    required VisitEvaluation evaluation,
  }) async {
    if (failure case final failure?) throw failure;
    completed = evaluation;
  }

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
    _sessionUuid = sessionUuid;
    return TrackingSession(
      sessionUuid: sessionUuid,
      status: 'IN_PROGRESS',
      startedAt: capturedAt,
      checkIn: location,
    );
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
  }) async => TrackingSession(
    sessionUuid: sessionUuid,
    status: status,
    startedAt: capturedAt.subtract(const Duration(minutes: 10)),
    finishedAt: capturedAt,
    checkIn: location,
    checkOut: location,
  );

  @override
  Future<TrackingSession> getTracking({
    required String accessToken,
    required int visitId,
  }) async {
    if (closedStatus case final status?) {
      return TrackingSession(
        sessionUuid: _sessionUuid!,
        status: status,
        startedAt: DateTime.now(),
        checkIn: null,
      );
    }
    throw const VisitException('Sin tracking');
  }

  @override
  Future<void> rescheduleVisit({
    required String accessToken,
    required int visitId,
    required RescheduleRequest request,
    TrackingCheckOut? checkOut,
  }) async {
    if (failure case final failure?) throw failure;
    rescheduled = request;
    rescheduleCheckOut = checkOut;
  }
}

class FakeTrackingStore implements TrackingStore {
  PendingTrackingSession? pending;

  @override
  Future<void> clearPending() async => pending = null;

  @override
  Future<String> installationIdentifier() async => 'installation-id';

  @override
  Future<PendingTrackingSession?> readPending({required int ownerId}) async =>
      pending;

  @override
  Future<void> savePending({
    required int ownerId,
    required PendingTrackingSession session,
  }) async => pending = session;
}

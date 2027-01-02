import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mercurius/core/theme/app_theme.dart';
import 'package:mercurius/features/auth/domain/auth_models.dart';
import 'package:mercurius/features/auth/presentation/auth_controller.dart';
import 'package:mercurius/features/home/presentation/home_screen.dart';
import 'package:mercurius/features/visits/data/visit_api.dart';
import 'package:mercurius/features/visits/domain/medical_visit.dart';
import 'package:mercurius/features/visits/domain/visit_limits.dart';
import 'package:mercurius/features/visits/domain/work_plan.dart';
import 'package:mercurius/features/visits/presentation/visit_controller.dart';

import 'auth_controller_test.dart' show FakeAuthGateway, MemorySessionStore;
import 'visit_flow_test.dart'
    show
        FakeLocationGateway,
        FakeTrackingGateway,
        FakeTrackingStore,
        FakeVisitGateway,
        evaluation;

/// Lunes a viernes, de 08:00 a 21:00.
const _limits = VisitLimits(
  startMinute: 8 * 60,
  endMinute: 21 * 60,
  workDays: {0, 1, 2, 3, 4},
);

/// Martes 29 dic 2026.
DateTime _tuesday(int hour, [int minute = 0]) =>
    DateTime(2026, 12, 29, hour, minute);

MedicalVisit _visit(DateTime start, {DateTime? reopenedUntil}) => MedicalVisit(
  id: 152,
  doctorName: 'Ana López',
  visitorName: 'Carlos Rivera',
  status: 'Pendiente',
  plannedStart: start,
  plannedEnd: start.add(const Duration(minutes: 30)),
  reopenedUntil: reopenedUntil,
);

class _Clock {
  _Clock(this.value);
  DateTime value;
  DateTime call() => value;
}

void main() {
  late FakeTrackingGateway tracking;
  setUp(() => tracking = FakeTrackingGateway());

  VisitController controllerAt(
    _Clock clock, {
    MedicalVisit? visit,
    VisitLimits? limits = _limits,
  }) => VisitController(
    gateway: FakeVisitGateway([visit ?? _visit(_tuesday(9))])
      ..plan = limits == null ? null : WorkPlan(limits: limits),
    trackingGateway: tracking,
    trackingStore: FakeTrackingStore(),
    locationGateway: FakeLocationGateway(),
    accessToken: 'token',
    userId: 34,
    now: clock.call,
  );

  Future<VisitController> openHome(
    WidgetTester tester,
    _Clock clock, {
    MedicalVisit? visit,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final auth = AuthController(
      gateway: FakeAuthGateway(),
      sessionStore: MemorySessionStore()
        ..value = const UserSession(accessToken: 'token'),
    );
    await auth.initialize();
    final visits = controllerAt(clock, visit: visit);
    addTearDown(auth.dispose);
    addTearDown(visits.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: HomeScreen(controller: auth, visitController: visits),
      ),
    );
    await tester.pumpAndSettle();
    return visits;
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  test('lee el horario y los días del visitador', () async {
    final paths = <String>[];
    final plan = await VisitApi(
      baseUrl: 'https://example.test',
      client: MockClient((request) async {
        paths.add(request.url.path);
        return http.Response(
          jsonEncode(
            request.url.path.endsWith('visit-hours')
                ? {
                    'visit_hours': {'start': '07:30', 'end': '18:00'},
                  }
                : {
                    'config': {
                      'is_active': true,
                      'work_days': [0, 2, 5],
                    },
                  },
          ),
          200,
        );
      }),
    ).getPlan(accessToken: 't');
    final limits = plan.limits;

    expect(paths, [
      '/medical-visitor/visit-hours',
      '/medical-visitor/my-config',
    ]);
    expect(limits.hoursLabel, '07:30 a 18:00');
    expect(limits.daysLabel, 'lun, mié y sáb');
  });

  test('sin horario o con configuración inactiva no hay límite', () {
    final limits = VisitLimits.fromJson(
      visitHours: const {'start': null, 'end': null},
      config: const {
        'is_active': false,
        'work_days': [0],
      },
    );
    expect(limits.hoursLabel, isNull);
    expect(limits.daysLabel, isNull);
    expect(limits.allowsHours(_tuesday(3)), isTrue);
    expect(limits.isWorkDay(_tuesday(3)), isTrue);
  });

  test('el horario incluye los extremos y no cruza de día', () {
    expect(_limits.daysLabel, 'lun a vie');
    expect(_limits.allowsHours(_tuesday(8), _tuesday(21)), isTrue);
    expect(_limits.allowsHours(_tuesday(7, 59)), isFalse);
    expect(_limits.allowsHours(_tuesday(20, 45), _tuesday(21, 1)), isFalse);
    expect(
      _limits.allowsHours(_tuesday(20), DateTime(2026, 12, 30, 9)),
      isFalse,
    );
  });

  test('no inicia fuera del horario ni en un día no laboral', () async {
    final clock = _Clock(_tuesday(7, 30));
    final early = controllerAt(clock);
    await early.loadVisits();
    expect(await early.startVisit(early.visits.single), isFalse);
    expect(early.errorMessage, contains('08:00 a 21:00'));
    clock.value = _tuesday(8);
    expect(await early.startVisit(early.visits.single), isTrue);

    final saturday = DateTime(2027, 1, 2, 10);
    final weekend = controllerAt(_Clock(saturday), visit: _visit(saturday));
    await weekend.loadVisits();
    expect(await weekend.startVisit(weekend.visits.single), isFalse);
    expect(weekend.errorMessage, contains('lun a vie'));
  });

  test('una visita reabierta no depende del horario', () async {
    final controller = controllerAt(
      _Clock(_tuesday(21, 30)),
      visit: _visit(_tuesday(9), reopenedUntil: _tuesday(23)),
    );
    await controller.loadVisits();
    expect(await controller.startVisit(controller.visits.single), isTrue);
    expect(controller.completionBlock, isNull);
  });

  test('si no se pudo leer el horario, decide el servidor', () async {
    final controller = controllerAt(_Clock(_tuesday(22)), limits: null);
    await controller.loadVisits();
    expect(controller.errorMessage, isNull);
    expect(await controller.startVisit(controller.visits.single), isTrue);
  });

  test('no completa si el horario terminó mientras llenaba', () async {
    final clock = _Clock(_tuesday(20, 50));
    final controller = controllerAt(clock);
    await controller.loadVisits();
    await controller.startVisit(controller.visits.single);

    clock.value = _tuesday(21, 1);
    expect(await controller.finishVisit(evaluation), isNull);
    expect(controller.takeError(), contains('08:00 a 21:00'));
    expect(tracking.completed, isNull);
    expect(controller.activeVisit, isNotNull);

    clock.value = _tuesday(21);
    expect(await controller.finishVisit(evaluation), isNotNull);
  });

  test('sin horario tampoco completa una visita iniciada otro día', () async {
    final clock = _Clock(_tuesday(22));
    final controller = controllerAt(clock, limits: null);
    await controller.loadVisits();
    await controller.startVisit(controller.visits.single);
    expect(controller.completionBlock, isNull);
    clock.value = DateTime(2026, 12, 30, 0, 5);
    expect(controller.completionBlock, contains('otro día'));
  });

  testWidgets('el visitador no ve las coordenadas', (tester) async {
    final visits = await openHome(tester, _Clock(_tuesday(10)));
    await visits.startVisit(visits.visits.single);
    await tester.pumpAndSettle();
    expect(find.text('Ubicación inicial'), findsOneWidget);
    expect(find.text('Registrada'), findsOneWidget);
    expect(find.textContaining('14.07'), findsNothing);
    expect(find.textContaining('87.19'), findsNothing);
  });

  testWidgets('muestra el horario y ofrece iniciar al abrir', (tester) async {
    final clock = _Clock(_tuesday(7, 59));
    await openHome(tester, clock);

    expect(find.text('Visitas de 08:00 a 21:00, lun a vie'), findsOneWidget);
    expect(find.textContaining('fuera de tu horario'), findsOneWidget);
    expect(find.text('Iniciar visita'), findsNothing);
    expect(find.text('Reagendar'), findsOneWidget);

    clock.value = _tuesday(8);
    await tester.pump(const Duration(minutes: 1));
    expect(find.textContaining('fuera de tu horario'), findsNothing);
    expect(find.text('Iniciar visita'), findsOneWidget);
  });

  testWidgets('pasado el horario no pide la evaluación', (tester) async {
    final clock = _Clock(_tuesday(20, 50));
    final visits = await openHome(tester, clock);
    await visits.startVisit(visits.visits.single);
    await tester.pumpAndSettle();
    expect(find.text('Hora límite para completarla'), findsOneWidget);
    expect(find.text('21:00'), findsOneWidget);

    clock.value = _tuesday(21, 5);
    await tapText(tester, 'Finalizar visita');
    expect(find.text('Completar'), findsNothing);
    expect(find.text('Selecciona la efectividad'), findsNothing);
    expect(find.textContaining('Completa la visita en'), findsWidgets);
  });

  testWidgets('reagendar propone un día laboral y respeta el horario', (
    tester,
  ) async {
    // Viernes: el siguiente día laboral es el lunes 4 de enero.
    final friday = DateTime(2027, 1, 1, 20, 45);
    await openHome(tester, _Clock(friday), visit: _visit(friday));

    await tapText(tester, 'Reagendar');
    expect(find.text('lun 4 ene 2027'), findsOneWidget);
    expect(find.text('20:30'), findsOneWidget);
    expect(find.text('Tu horario: 08:00 a 21:00'), findsOneWidget);
    expect(find.text('Tus días de visita: lun a vie'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'El médico no estaba');
    await tapText(tester, '30 minutos');
    await tapText(tester, '60 minutos');
    expect(find.textContaining('sería de 20:30 a 21:30'), findsOneWidget);
    await tapText(tester, 'Reagendar');
    expect(tracking.rescheduled, isNull);

    await tapText(tester, '60 minutos');
    await tapText(tester, '30 minutos');
    await tapText(tester, 'Reagendar');
    expect(tracking.rescheduled?.plannedStart, DateTime(2027, 1, 4, 20, 30));
  });
}

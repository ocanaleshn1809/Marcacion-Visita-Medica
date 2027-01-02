import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mercurius/core/theme/app_theme.dart';
import 'package:mercurius/features/auth/domain/auth_models.dart';
import 'package:mercurius/features/auth/presentation/auth_controller.dart';
import 'package:mercurius/features/home/presentation/home_screen.dart';
import 'package:mercurius/features/visits/data/tracking_api.dart';
import 'package:mercurius/features/visits/data/visit_api.dart';
import 'package:mercurius/features/visits/domain/medical_visit.dart';
import 'package:mercurius/features/visits/domain/visit_details.dart';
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
        evaluation,
        pendingVisit;

const _change = {
  'previous_doctor_name': 'Luis Paz',
  'reason': 'El médico está de viaje',
  'changed_at': '2026-12-29T16:00:00Z',
  'changed_by': 'Laura Méndez',
};

void main() {
  late FakeTrackingGateway tracking;
  late FakeVisitGateway gateway;
  setUp(() {
    tracking = FakeTrackingGateway();
    gateway = FakeVisitGateway([pendingVisit]);
  });

  Future<VisitController> openHome(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final auth = AuthController(
      gateway: FakeAuthGateway(),
      sessionStore: MemorySessionStore()
        ..value = const UserSession(accessToken: 'token'),
    );
    await auth.initialize();
    final visits = VisitController(
      gateway: gateway,
      trackingGateway: tracking,
      trackingStore: FakeTrackingStore(),
      locationGateway: FakeLocationGateway(),
      accessToken: 'token',
      userId: 34,
    );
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

  test('lee la meta y el avance del día', () async {
    final plan = await VisitApi(
      baseUrl: 'https://example.test',
      client: MockClient(
        (request) async => http.Response(
          jsonEncode(
            request.url.path.endsWith('visit-hours')
                ? {
                    'visit_hours': {'start': '08:00', 'end': '21:00'},
                  }
                : {
                    'config': {'visits_per_day_target': 10, 'is_active': true},
                    'pending_visits': {'expired_this_month': 2},
                    'completed_today': 6,
                  },
          ),
          200,
        ),
      ),
    ).getPlan(accessToken: 't');

    expect(plan.dailyGoal, 10);
    expect(plan.completedToday, 6);
    expect(plan.expiredThisMonth, 2);
    expect(plan.isGoalReached, isFalse);
  });

  test('lee el contacto y el cambio de médico del detalle', () async {
    final details = await TrackingApi(
      baseUrl: 'https://example.test',
      client: MockClient((request) async {
        expect(request.url.path, '/medical-visit/152');
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'doctor': {
                'phone': '+504 9999-1234',
                'secretaries': [
                  {'id': 1, 'full_name': 'Rosa Díaz'},
                ],
              },
              'clinic': {'name': 'Clínica Centro', 'address': ''},
              'specialty': {'name': 'Pediatría'},
              'doctor_change_summary': _change,
            }),
          ),
          200,
        );
      }),
    ).getVisitDetails(accessToken: 't', visitId: 152);

    expect(details.callUri.toString(), 'tel:+50499991234');
    expect(details.mapUri?.queryParameters['query'], 'Clínica Centro');
    expect(details.secretaries, ['Rosa Díaz']);
    expect(details.clinicAddress, isNull);
    expect(details.doctorChange?.previousDoctor, 'Luis Paz');
  });

  test('sin teléfono ni clínica no ofrece llamar ni buscar', () {
    final details = VisitDetails.fromJson(const {
      'doctor': {'phone': ' - ', 'secretaries': []},
      'clinic': null,
    });
    expect(details.callUri, isNull);
    expect(details.mapUri, isNull);
    expect(details.doctorChange, isNull);
  });

  testWidgets('el plan muestra el avance y se actualiza al completar', (
    tester,
  ) async {
    gateway.plan = const WorkPlan(
      dailyGoal: 10,
      completedToday: 8,
      expiredThisMonth: 1,
    );
    final visits = await openHome(tester);
    expect(find.text('8 de 10 completadas'), findsOneWidget);
    expect(
      find.text('Te faltan 2 visitas para tu meta de hoy'),
      findsOneWidget,
    );
    expect(find.text('1 visita vencida este mes'), findsOneWidget);

    await visits.startVisit(visits.visits.single);
    await tester.pumpAndSettle();
    expect(find.text('Mi plan de hoy'), findsNothing);

    gateway.plan = const WorkPlan(dailyGoal: 10, completedToday: 9);
    await visits.finishVisit(evaluation);
    await tester.pumpAndSettle();
    expect(find.text('Te falta 1 visita para tu meta de hoy'), findsOneWidget);
  });

  testWidgets('el plan distingue meta cumplida, sin meta y día libre', (
    tester,
  ) async {
    gateway.plan = const WorkPlan(dailyGoal: 2, completedToday: 2);
    final visits = await openHome(tester);
    expect(find.text('¡Meta del día cumplida!'), findsOneWidget);

    gateway.plan = const WorkPlan(completedToday: 1);
    await visits.loadVisits();
    await tester.pumpAndSettle();
    expect(find.text('1 completada'), findsOneWidget);
    expect(find.text('Sin meta diaria configurada'), findsOneWidget);

    gateway.plan = WorkPlan(
      dailyGoal: 2,
      limits: VisitLimits(workDays: {DateTime.now().weekday % 7}),
    );
    await visits.loadVisits();
    await tester.pumpAndSettle();
    expect(find.text('Hoy no es tu día laboral'), findsOneWidget);

    // Si falla la consulta se conserva lo último que se supo.
    gateway.plan = null;
    await visits.loadVisits();
    await tester.pumpAndSettle();
    expect(find.text('Hoy no es tu día laboral'), findsOneWidget);
  });

  testWidgets('la tarjeta avisa el cambio de médico', (tester) async {
    final start = pendingVisit.plannedStart!;
    gateway = FakeVisitGateway([
      MedicalVisit.fromJson({
        'id': 152,
        'doctor': {'name1': 'Ana', 'last_name1': 'López'},
        'status': 'Pendiente',
        'start_date_plan': start.toIso8601String(),
        'doctor_change_summary': _change,
      }),
    ]);
    await openHome(tester);
    expect(find.textContaining('Antes: Luis Paz'), findsOneWidget);
    expect(find.textContaining('Laura Méndez'), findsNothing);

    await tapText(tester, 'Ver detalles');
    expect(find.textContaining('Cambiado por Laura Méndez'), findsOneWidget);
  });

  testWidgets('llama al médico y avisa si no hay con qué', (tester) async {
    final launched = <String>[];
    var canOpen = true;
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      launched.add((call.arguments as Map)['url'] as String);
      return canOpen;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    tracking.details = const VisitDetails(
      phone: '9999-1234',
      clinicName: 'Clínica Centro',
    );
    await openHome(tester);
    await tapText(tester, 'Ver detalles');
    await tapText(tester, 'Llamar al médico');
    expect(launched, ['tel:99991234']);

    canOpen = false;
    await tapText(tester, 'Buscar clínica en el mapa');
    expect(launched.last, contains('query=Cl%C3%ADnica+Centro'));
    expect(find.text('No se pudo abrir el mapa.'), findsOneWidget);
  });

  for (final (status, label, code, source) in [
    ('Completada', 'Comentario de cierre', 'APP', 'Aplicación móvil'),
    ('Completada', 'Comentario de cierre', 'WEB', 'Portal web'),
    ('Pendiente', 'Notas', null, null),
  ]) {
    testWidgets('el detalle de una visita $status ($code) muestra «$label»', (
      tester,
    ) async {
      final now = DateTime.now();
      gateway = FakeVisitGateway([
        MedicalVisit(
          id: 7,
          doctorName: 'Ana López',
          visitorName: 'Carlos',
          status: status,
          plannedStart: now,
          plannedEnd: now.add(const Duration(minutes: 30)),
        ),
      ]);
      tracking.details = VisitDetails.fromJson({
        'notes': 'Entregué los Epockets',
        'completion_source': code,
      });
      await openHome(tester);
      await tapText(tester, 'Ver detalles');
      expect(find.text('Entregué los Epockets'), findsOneWidget);
      expect(find.text(label), findsOneWidget);
      expect(
        find.text('Completada desde'),
        source == null ? findsNothing : findsOneWidget,
      );
      if (source != null) expect(find.text(source), findsOneWidget);
    });
  }

  testWidgets('sin datos lo dice y no muestra botones', (tester) async {
    await openHome(tester);
    await tapText(tester, 'Ver detalles');
    expect(find.text('Sin registrar'), findsNWidgets(4));
    expect(find.text('Llamar al médico'), findsNothing);
    expect(find.text('Buscar clínica en el mapa'), findsNothing);
  });

  testWidgets('si falla el detalle deja reintentar', (tester) async {
    tracking.failure = const VisitException('Sin conexión');
    await openHome(tester);
    await tapText(tester, 'Ver detalles');
    expect(find.text('Sin conexión'), findsOneWidget);
    tracking.failure = null;
    await tapText(tester, 'Reintentar');
    expect(find.text('Teléfono del médico'), findsOneWidget);
  });
}

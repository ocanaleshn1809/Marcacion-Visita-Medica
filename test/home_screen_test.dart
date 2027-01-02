import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mercurius/app.dart';
import 'package:mercurius/core/theme/app_colors.dart';
import 'package:mercurius/core/theme/app_theme.dart';
import 'package:mercurius/core/utils/format_dates.dart';
import 'package:mercurius/features/auth/domain/auth_models.dart';
import 'package:mercurius/features/auth/presentation/auth_controller.dart';
import 'package:mercurius/features/auth/presentation/login_screen.dart';
import 'package:mercurius/features/home/presentation/home_screen.dart';
import 'package:mercurius/features/visits/data/visit_api.dart';
import 'package:mercurius/features/visits/domain/medical_visit.dart';
import 'package:mercurius/features/visits/domain/visit_evaluation.dart';
import 'package:mercurius/features/visits/presentation/visit_controller.dart';

import 'auth_controller_test.dart' show FakeAuthGateway, MemorySessionStore;
import 'visit_flow_test.dart'
    show
        FakeLocationGateway,
        FakeTrackingGateway,
        FakeTrackingStore,
        FakeVisitGateway,
        pendingVisit,
        visitIn;

void main() {
  late FakeTrackingGateway tracking;
  setUp(() => tracking = FakeTrackingGateway());

  Future<VisitController> openHome(
    WidgetTester tester, {
    ThemeData? theme,
    List<MedicalVisit>? items,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final auth = AuthController(
      gateway: FakeAuthGateway(),
      sessionStore: MemorySessionStore()
        ..value = const UserSession(
          accessToken: 'token',
          roleName: 'Visitador Médico',
        ),
    );
    await auth.initialize();
    final visits = VisitController(
      gateway: FakeVisitGateway([
        ...items ?? [pendingVisit],
      ]),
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
        theme: theme ?? AppTheme.light,
        home: HomeScreen(controller: auth, visitController: visits),
      ),
    );
    await tester.pumpAndSettle();
    return visits;
  }

  Future<VisitController> openActiveVisit(
    WidgetTester tester, {
    ThemeData? theme,
  }) async {
    final visits = await openHome(tester, theme: theme);
    await visits.startVisit(visits.visits.single);
    await tester.pumpAndSettle();
    return visits;
  }

  testWidgets('la barra superior muestra el logo de la app', (tester) async {
    await openActiveVisit(tester);

    expect(
      find.descendant(of: find.byType(AppBar), matching: find.byType(Image)),
      findsOneWidget,
    );
    expect(find.text('Core Visit Point'), findsOneWidget);
  });

  testWidgets('se ve quién inició sesión, su perfil y la fecha', (
    tester,
  ) async {
    await openActiveVisit(tester);

    expect(find.text('Sesión iniciada como'), findsOneWidget);
    expect(find.text('Visitador'), findsOneWidget);
    expect(find.text('Visitador Médico'), findsOneWidget);
    expect(find.text(formatFullWeekdayDate(DateTime.now())), findsOneWidget);
  });

  testWidgets('cancelar la confirmación deja la visita en curso', (
    tester,
  ) async {
    final visits = await openActiveVisit(tester);

    await tester.tap(find.text('Finalizar visita'));
    await tester.pumpAndSettle();
    expect(find.text('Completar'), findsOneWidget);
    expect(visits.activeVisit, isNotNull);

    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(visits.activeVisit, isNotNull);
    expect(find.text('Visita en curso'), findsOneWidget);
  });

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(text).last, warnIfMissed: false);
    await tester.pumpAndSettle();
  }

  Future<void> writeClosing(WidgetTester tester, String text) async {
    final field = find.widgetWithText(
      TextField,
      'Resultados, acuerdos o pendientes de la visita',
    );
    await tester.ensureVisible(field);
    await tester.enterText(field, text);
    await tester.pumpAndSettle();
  }

  Future<void> evaluate(
    WidgetTester tester, {
    required int stars,
    String? comment = 'Pidió muestras',
  }) async {
    await tapText(tester, 'Finalizar visita');
    await tapText(tester, 'Selecciona el tipo de evento');
    await tapText(tester, 'Entrega de regalos');
    await tapText(tester, 'Selecciona la efectividad');
    await tapText(tester, 'Efectivo');
    await tapText(tester, 'Selecciona la razón');
    await tapText(tester, 'Se logró el objetivo');
    final star = find.byTooltip('$stars estrellas');
    await tester.ensureVisible(star);
    await tester.pumpAndSettle();
    await tester.tap(star);
    await tester.pumpAndSettle();
    if (comment != null) await writeClosing(tester, comment);
  }

  testWidgets('completa la visita con la evaluación y la nota de la app', (
    tester,
  ) async {
    final visits = await openActiveVisit(tester);

    await evaluate(tester, stars: 4, comment: null);
    await tapText(tester, 'Completar');
    expect(find.text('Escribe el comentario de cierre.'), findsOneWidget);
    expect(tracking.completed, isNull);
    await writeClosing(tester, 'Pidió muestras');
    await tapText(tester, 'Completar');

    expect(visits.activeVisit, isNull);
    expect(find.text('Visita completada'), findsOneWidget);
    expect(tracking.completed?.eventId, 3);
    expect(tracking.completed?.reasonId, 2);
    expect(tracking.completed?.rating, 4);
    const comment = 'Pidió muestras';
    expect(tracking.completed?.notes, comment);
    expect(find.text('Comentario de cierre'), findsOneWidget);
    expect(find.text(comment), findsOneWidget);
  });

  testWidgets('no deja completar sin evaluación', (tester) async {
    final visits = await openActiveVisit(tester);

    await tapText(tester, 'Finalizar visita');
    await tapText(tester, 'Completar');

    expect(find.text('Selecciona el tipo de evento.'), findsOneWidget);
    expect(find.text('Selecciona la efectividad.'), findsOneWidget);
    expect(find.text('Califica al médico.'), findsOneWidget);
    expect(visits.activeVisit, isNotNull);
    expect(tracking.completed, isNull);
  });

  testWidgets('una calificación baja exige comentario', (tester) async {
    await openActiveVisit(tester);

    await evaluate(tester, stars: 2);
    await tapText(tester, 'Completar');
    expect(tracking.completed, isNull);

    await tester.enterText(
      find.byType(TextField).first,
      'No permitió la entrada',
    );
    await tapText(tester, 'Completar');
    expect(tracking.completed?.comments, 'No permitió la entrada');
  });

  testWidgets('si falla, conserva la evaluación y muestra el motivo', (
    tester,
  ) async {
    tracking.failure = const VisitException('Fuera del horario de visitas');
    await openActiveVisit(tester);

    await evaluate(tester, stars: 4);
    await tapText(tester, 'Completar');

    expect(find.text('Fuera del horario de visitas'), findsOneWidget);
    expect(find.text('Se logró el objetivo'), findsOneWidget);
    tracking.failure = null;
    await tapText(tester, 'Completar');
    expect(find.text('Visita completada'), findsOneWidget);
  });

  testWidgets(
    'si ya se completó en Interactive Core solo cierra la marcación',
    (tester) async {
      tracking.form = const CompletionForm(
        visitStatus: 'Completada',
        reasons: [],
      );
      final visits = await openActiveVisit(tester);

      await tapText(tester, 'Finalizar visita');
      expect(find.text('Selecciona la efectividad'), findsNothing);
      await tapText(tester, 'Finalizar');

      expect(visits.activeVisit, isNull);
      expect(tracking.completed, isNull);
    },
  );

  testWidgets('reagenda desde la lista sin iniciar la visita', (tester) async {
    await openHome(tester);

    await tapText(tester, 'Reagendar');
    await tester.enterText(find.byType(TextField).first, 'El médico no estaba');
    await tapText(tester, 'Reagendar');

    expect(tracking.rescheduled?.reason, 'El médico no estaba');
    expect(tracking.rescheduleCheckOut, isNull);
    expect(find.textContaining('Visita reagendada para'), findsOneWidget);
  });

  testWidgets('los días siguientes se ven y se reagendan, sin iniciar', (
    tester,
  ) async {
    final visits = await openHome(
      tester,
      items: [
        pendingVisit,
        visitIn(1, id: 2, doctor: 'Luis Paz'),
      ],
    );
    expect(find.text('Ana López'), findsOneWidget);
    expect(find.text('Luis Paz'), findsNothing);

    await visits.selectDay(visits.visits.last.plannedStart!);
    await tester.pumpAndSettle();
    expect(find.text('Ana López'), findsNothing);
    expect(find.text('Luis Paz'), findsOneWidget);
    expect(find.text('Iniciar visita'), findsNothing);
    expect(find.text('Reagendar'), findsOneWidget);

    await tester.tap(find.byTooltip('Semana siguiente'));
    await tester.pumpAndSettle();
    expect(
      find.text('No tienes visitas ni eventos para este día'),
      findsOneWidget,
    );
  });

  testWidgets('al reagendar lleva al nuevo día', (tester) async {
    final visits = await openHome(tester);

    await tapText(tester, 'Reagendar');
    await tester.enterText(find.byType(TextField).first, 'El médico no estaba');
    await tapText(tester, 'Reagendar');

    final today = visits.today;
    expect(
      visits.selectedDay,
      DateTime(today.year, today.month, today.day + 1),
    );
  });

  testWidgets('elige cualquier fecha y vuelve a hoy', (tester) async {
    final old = visitIn(-60, id: 3, doctor: 'Luis Paz');
    final visits = await openHome(tester, items: [pendingVisit, old]);
    expect(find.text('Ir a hoy'), findsNothing);

    await tester.tap(find.byIcon(Icons.calendar_month_outlined));
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsOneWidget);
    await tester.tap(find.text('Aceptar'));
    await tester.pumpAndSettle();

    await visits.selectDay(old.plannedStart!);
    await tester.pumpAndSettle();
    expect(find.text('Luis Paz'), findsOneWidget);
    expect(find.textContaining('Este día ya pasó'), findsOneWidget);
    expect(find.text('Iniciar visita'), findsNothing);
    expect(find.text('Reagendar'), findsNothing);
    expect(find.text('Ver detalles'), findsOneWidget);

    await tapText(tester, 'Ir a hoy');
    expect(visits.isTodaySelected, isTrue);
    expect(find.text('Ana López'), findsOneWidget);
  });

  testWidgets('la visita en curso muestra clínica, especialidad y horario', (
    tester,
  ) async {
    final visits = await openHome(
      tester,
      items: [
        MedicalVisit.fromJson({
          'id': 152,
          'doctor': {'name1': 'Ana', 'last_name1': 'López'},
          'clinic': {'id': 1, 'name': 'Clínica Centro', 'address': 'Centro'},
          'specialty': {'id': 2, 'name': 'Pediatría'},
          'start_date_plan': pendingVisit.plannedStart!.toIso8601String(),
          'end_date_plan': pendingVisit.plannedEnd!.toIso8601String(),
          'status': 'Pendiente',
        }),
      ],
    );
    await visits.startVisit(visits.visits.single);
    await tester.pumpAndSettle();

    expect(find.text('Visita en curso'), findsOneWidget);
    expect(find.text('Clínica Centro'), findsOneWidget);
    expect(find.text('Pediatría'), findsOneWidget);
    expect(find.text('09:00 – 09:30'), findsOneWidget);
  });

  MedicalVisit event({int days = 0}) {
    final now = DateTime.now();
    return MedicalVisit.fromJson({
      'id': 90,
      'is_special_event': true,
      'special_event_name': 'Congreso de pediatría',
      'event_summary': {'id': 6, 'event': 'Congreso Médico'},
      'start_date_plan': DateTime(
        now.year,
        now.month,
        now.day,
        8,
      ).toIso8601String(),
      'end_date_plan': DateTime(
        now.year,
        now.month,
        now.day + days,
        17,
      ).toIso8601String(),
      // Aun pendiente (dato antiguo), el servidor no permite marcarlo.
      'status': 'Pendiente',
    });
  }

  testWidgets('un evento muestra sus detalles y no se inicia ni reagenda', (
    tester,
  ) async {
    final visits = await openHome(tester, items: [event()]);

    expect(find.text('Congreso de pediatría'), findsOneWidget);
    expect(find.text('Evento: Congreso Médico'), findsOneWidget);
    expect(find.text('1 evento'), findsOneWidget);
    expect(find.text('Iniciar visita'), findsNothing);
    expect(find.text('Reagendar'), findsNothing);
    expect(await visits.startVisit(visits.visits.single), isFalse);

    await tapText(tester, 'Ver detalles');
    expect(find.text('Cuenta para el KPI'), findsOneWidget);
    expect(find.text('Llevar material de la marca.'), findsOneWidget);
  });

  testWidgets('un evento de varios días muestra sus fechas', (tester) async {
    final visits = await openHome(tester, items: [event(days: 2)]);
    final today = visits.today;
    DateTime day(int days) =>
        DateTime(today.year, today.month, today.day + days);
    expect(visits.visitsOn(day(2)), hasLength(1));
    expect(visits.visitsOn(day(3)), isEmpty);
    final range = '${formatDate(day(0))} – ${formatDate(day(2))}';
    expect(find.text(range), findsOneWidget);
  });

  testWidgets('si los detalles del evento fallan se puede reintentar', (
    tester,
  ) async {
    tracking.failure = const VisitException('Sin conexión');
    await openHome(tester, items: [event()]);

    await tapText(tester, 'Ver detalles');
    expect(find.text('Sin conexión'), findsOneWidget);
    tracking.failure = null;
    await tapText(tester, 'Reintentar');
    expect(find.text('Llevar material de la marca.'), findsOneWidget);
  });

  testWidgets('la visita en curso toma los colores del modo oscuro', (
    tester,
  ) async {
    await openActiveVisit(tester, theme: AppTheme.dark);

    final name = tester.widget<Text>(find.text('Ana López'));
    expect(name.style?.color, AppColors.dark.textStrong);
  });

  testWidgets('la app sigue el modo del teléfono y el acceso queda claro', (
    tester,
  ) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final auth = AuthController(
      gateway: FakeAuthGateway(),
      sessionStore: MemorySessionStore(),
    );
    addTearDown(auth.dispose);
    Brightness brightnessOf(Type type) =>
        Theme.of(tester.element(find.byType(type).first)).brightness;

    await tester.pumpWidget(MercuriusApp(authController: auth));
    expect(brightnessOf(Scaffold), Brightness.dark);

    await tester.pump(const Duration(milliseconds: 600));
    expect(brightnessOf(LoginScreen), Brightness.light);
  });

  for (final (name, c) in [
    ('claro', AppColors.light),
    ('oscuro', AppColors.dark),
  ]) {
    test('los textos se leen en modo $name (contraste 4.5)', () {
      double contrast(Color a, Color b) {
        final x = a.computeLuminance(), y = b.computeLuminance();
        return ((x > y ? x : y) + .05) / ((x > y ? y : x) + .05);
      }

      final pairs = {
        'principal': (c.textPrimary, c.background),
        'tenue en tarjeta': (c.textMuted, c.surface),
        'tenue en fondo': (c.textMuted, c.background),
        'tenue en recuadro': (c.textMuted, c.surfaceInset),
        'botón': (AppColors.onBrand, c.brand),
        'enlace': (c.brandInk, c.surface),
        'en curso': (c.brandInk, c.brandSurface),
        'error': (c.dangerInk, c.dangerSurface),
        'error de campo': (c.danger, c.surface),
        'hecho': (c.successInk, c.successSurface),
        'pendiente': (c.warningInk, c.warningSurface),
        'reagendada': (c.rescheduledInk, c.rescheduledSurface),
        'neutro': (c.textSecondary, c.neutralSurface),
        'contador': (c.textPrimary, c.border),
      };
      for (final MapEntry(:key, value: (ink, surface)) in pairs.entries) {
        expect(contrast(ink, surface), greaterThanOrEqualTo(4.5), reason: key);
      }
    });
  }
}

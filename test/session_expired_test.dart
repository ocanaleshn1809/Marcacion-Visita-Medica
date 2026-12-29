import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mercurius/app.dart';
import 'package:mercurius/core/theme/app_theme.dart';
import 'package:mercurius/features/auth/data/session_client.dart';
import 'package:mercurius/features/auth/domain/auth_models.dart';
import 'package:mercurius/features/auth/presentation/auth_controller.dart';
import 'package:mercurius/features/auth/presentation/login_screen.dart';
import 'package:mercurius/features/home/presentation/home_screen.dart';
import 'package:mercurius/features/visits/data/tracking_api.dart';
import 'package:mercurius/features/visits/presentation/visit_controller.dart';

import 'auth_controller_test.dart' show FakeAuthGateway, MemorySessionStore;
import 'visit_flow_test.dart'
    show FakeLocationGateway, FakeTrackingStore, FakeVisitGateway, pendingVisit;

void main() {
  late MemorySessionStore store;
  late AuthController auth;
  final rejects = MockClient(
    (_) async => http.Response('{"success": false}', 401),
  );

  setUp(() async {
    store = MemorySessionStore()
      ..rememberedEmail = 'carlos@empresa.com'
      ..value = const UserSession(accessToken: 'vencido');
    auth = AuthController(gateway: FakeAuthGateway(), sessionStore: store);
    await auth.initialize();
  });
  tearDown(() => auth.dispose());

  test('una respuesta atrasada no cierra la sesión nueva', () {
    auth.expireSession('otro-token');
    expect(auth.isSessionExpired, isFalse);
  });

  testWidgets('avisa sobre la ventana abierta y vuelve al acceso', (
    tester,
  ) async {
    final visits = VisitController(
      gateway: FakeVisitGateway([pendingVisit]),
      trackingGateway: TrackingApi(
        client: SessionClient(auth, inner: rejects),
        baseUrl: 'https://example.test',
      ),
      trackingStore: FakeTrackingStore(),
      locationGateway: FakeLocationGateway(),
      accessToken: 'vencido',
      userId: 34,
    );
    addTearDown(visits.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ListenableBuilder(
          listenable: auth,
          builder: (context, _) => auth.status == AuthStatus.authenticated
              ? HomeScreen(controller: auth, visitController: visits)
              : LoginScreen(controller: auth),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final reschedule = find.text('Reagendar');
    await tester.ensureVisible(reschedule);
    await tester.pumpAndSettle();
    await tester.tap(reschedule);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'El médico no estaba');
    await tester.ensureVisible(find.text('Reagendar').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reagendar').last);
    await tester.pumpAndSettle();
    expect(find.text('Tu sesión expiró'), findsOneWidget);

    // Ni «atrás» ni tocar afuera la cierran.
    await tester.binding.handlePopRoute();
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.text('Tu sesión expiró'), findsOneWidget);

    await tester.tap(find.text('Reintentar'));
    // El acceso tiene una animación continua: no llega a detenerse.
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('carlos@empresa.com'), findsOneWidget);
    expect(store.value, isNull);
  });

  testWidgets('la app completa muestra el aviso una sola vez', (tester) async {
    await tester.pumpWidget(MercuriusApp(authController: auth));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(HomeScreen), findsOneWidget);

    auth.expireSession('vencido');
    auth.expireSession('vencido');
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Tu sesión expiró'), findsOneWidget);
    await tester.tap(find.text('Reintentar').last);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('Tu sesión expiró'), findsNothing);
  });
}

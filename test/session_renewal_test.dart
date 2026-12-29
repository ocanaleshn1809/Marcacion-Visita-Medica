import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mercurius/features/auth/data/auth_api.dart';
import 'package:mercurius/features/auth/data/session_client.dart';
import 'package:mercurius/features/auth/domain/auth_models.dart';
import 'package:mercurius/features/auth/presentation/auth_controller.dart';
import 'package:mercurius/features/visits/data/tracking_api.dart';
import 'package:mercurius/features/visits/data/visit_api.dart';

import 'auth_controller_test.dart' show FakeAuthGateway, MemorySessionStore;

void main() {
  late FakeAuthGateway gateway;
  late MemorySessionStore store;
  late AuthController auth;
  late List<http.Request> sent;
  final url = Uri.parse('https://example.test/datos');

  /// Solo acepta el token «nuevo».
  http.Client server() => MockClient((request) async {
    sent.add(request);
    final accepted = request.headers['Authorization'] == 'Bearer nuevo';
    return http.Response('{}', accepted ? 200 : 401);
  });

  setUp(() async {
    sent = [];
    gateway = FakeAuthGateway()
      ..onRefresh = (_) async =>
          (accessToken: 'nuevo', refreshToken: 'renovacion-2');
    store = MemorySessionStore()
      ..value = const UserSession(
        accessToken: 'viejo',
        refreshToken: 'renovacion-1',
        roleName: 'Visitador Médico',
      );
    auth = AuthController(gateway: gateway, sessionStore: store);
    await auth.initialize();
  });
  tearDown(() => auth.dispose());

  test('renueva y repite la misma petición sin avisar', () async {
    final client = SessionClient(auth, inner: server());
    final response = await client.post(url, body: '{"nota":"añadida"}');

    expect(response.statusCode, 200);
    expect(sent, hasLength(2));
    expect(sent.last.method, 'POST');
    expect(utf8.decode(sent.last.bodyBytes), '{"nota":"añadida"}');
    expect(auth.isSessionExpired, isFalse);
    expect(store.value?.accessToken, 'nuevo');
    expect(store.value?.refreshToken, 'renovacion-2');
    expect(store.value?.roleName, 'Visitador Médico');

    await client.get(url);
    expect(sent, hasLength(3));
    expect(gateway.refreshes, 1);
  });

  test('varias peticiones a la vez renuevan una sola vez', () async {
    final gate = Completer<SessionTokens?>();
    gateway.onRefresh = (_) => gate.future;
    final client = SessionClient(auth, inner: server());
    final all = Future.wait([for (var i = 0; i < 3; i++) client.get(url)]);
    await pumpEventQueue();
    gate.complete((accessToken: 'nuevo', refreshToken: null));

    expect((await all).map((response) => response.statusCode), [200, 200, 200]);
    expect(gateway.refreshes, 1);
    expect(auth.session?.refreshToken, 'renovacion-1');
  });

  test('si el servidor no la renueva, la sesión expira', () async {
    gateway.onRefresh = null;
    final client = SessionClient(auth, inner: server());

    expect((await client.get(url)).statusCode, 401);
    expect(auth.isSessionExpired, isTrue);
  });

  test('sin conexión al renovar, la sesión sigue abierta', () async {
    gateway.onRefresh = (_) => throw const AuthException('Sin conexión');
    final api = TrackingApi(
      client: SessionClient(auth, inner: server()),
      baseUrl: 'https://example.test',
    );

    await expectLater(
      api.getEventDetails(accessToken: 'viejo', visitId: 1),
      throwsA(
        isA<VisitException>().having(
          (error) => error.message,
          'message',
          contains('Revisa tu conexión'),
        ),
      ),
    );
    expect(auth.isSessionExpired, isFalse);
  });

  test('una sesión guardada sin renovación pide volver a entrar', () async {
    store.value = const UserSession(accessToken: 'viejo');
    await auth.initialize();
    await SessionClient(auth, inner: server()).get(url);
    expect(gateway.refreshes, 0);
    expect(auth.isSessionExpired, isTrue);
  });

  test('una petición de la sesión anterior no usa la nueva', () async {
    final old = SessionClient(auth, inner: server());
    await auth.signOut();
    await auth.signIn(email: 'otra@empresa.com', password: 'clave');

    expect((await old.get(url)).statusCode, 401);
    expect(sent.single.headers['Authorization'], isNull);
    expect(gateway.refreshes, 0);
    expect(auth.isSessionExpired, isFalse);
  });

  test('sin «Recordar usuario» no guarda la sesión renovada', () async {
    await auth.signOut();
    await auth.signIn(email: 'a@empresa.com', password: 'clave');
    auth.session = const UserSession(
      accessToken: 'viejo',
      refreshToken: 'renovacion-1',
    );
    await SessionClient(auth, inner: server()).get(url);
    expect(auth.session?.accessToken, 'nuevo');
    expect(store.value, isNull);
  });

  test('lee y envía la cookie de renovación del servidor', () async {
    final cookies = <String, String?>{};
    final api = AuthApi(
      baseUrl: 'https://example.test',
      client: MockClient((request) async {
        cookies[request.url.path] = request.headers['Cookie'];
        return http.Response(
          jsonEncode({'access_token': 'a', 'requires_unit_selection': true}),
          200,
          headers: {
            'set-cookie':
                'otra=1; Path=/,refresh_token=r.${cookies.length}; '
                'expires=Wed, 30 Dec 2026 21:00:00 GMT; HttpOnly; Path=/',
          },
        );
      }),
    );

    final login = await api.login(email: 'a', password: 'b');
    expect(login.refreshToken, 'r.1');
    final unit = await api.selectUnit(
      temporaryToken: login.accessToken,
      refreshToken: login.refreshToken,
      access: const UnitAccess(
        unitCode: 'U',
        unitName: '',
        roleCode: 'R',
        roleName: '',
      ),
    );
    expect(unit.refreshToken, 'r.2');
    expect((await api.refresh('r.2')).refreshToken, 'r.3');
    await api.logout('a', refreshToken: 'r.3');
    expect(cookies, {
      '/auth/login': null,
      '/auth/select-unit/': 'refresh_token=r.1',
      '/auth/refresh': 'refresh_token=r.2',
      '/auth/logout': 'refresh_token=r.3',
    });
  });
}

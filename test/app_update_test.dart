import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mercurius/app.dart';
import 'package:mercurius/core/config/app_config.dart';
import 'package:mercurius/core/theme/app_theme.dart';
import 'package:mercurius/features/auth/presentation/auth_controller.dart';
import 'package:mercurius/features/auth/presentation/login_screen.dart';
import 'package:mercurius/features/update/data/app_release_api.dart';
import 'package:mercurius/features/update/domain/app_release.dart';
import 'package:mercurius/features/update/presentation/app_update_controller.dart';
import 'package:mercurius/features/update/presentation/app_update_layer.dart';

import 'auth_controller_test.dart' hide main;

class FakeReleases implements AppReleaseGateway {
  AppRelease? release;
  bool offline = false;
  int calls = 0;

  @override
  Future<AppRelease?> latest() async {
    calls++;
    if (offline) throw const SocketException('sin señal');
    return release;
  }
}

class MemoryAnnounced implements AnnouncedVersionStore {
  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> save(String version) async => value = version;
}

AppRelease release(String version, {String? min, String? url}) =>
    AppRelease.fromJson({
      'version': version,
      'min_version': min ?? '',
      'download_url': url ?? 'https://descargas.example/core.apk',
    });

const notice = 'Entendido';
const required = 'Actualizar ahora';

void mockLauncher(WidgetTester tester, bool Function(Object? url) open) {
  const channel = MethodChannel('plugins.flutter.io/url_launcher');
  final messenger = tester.binding.defaultBinaryMessenger;
  addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  messenger.setMockMethodCallHandler(
    channel,
    (call) async => open((call.arguments as Map)['url']),
  );
}

void main() {
  late FakeReleases gateway;
  late MemoryAnnounced store;
  late AppUpdateController updates;

  setUp(() {
    gateway = FakeReleases();
    store = MemoryAnnounced();
    updates = AppUpdateController(
      gateway: gateway,
      store: store,
      installedVersion: '1.0.0',
    );
  });

  Future<void> openApp(WidgetTester tester) async {
    final auth = AuthController(
      gateway: FakeAuthGateway(),
      sessionStore: MemorySessionStore(),
    );
    addTearDown(auth.dispose);
    await tester.pumpWidget(
      MercuriusApp(authController: auth, updateController: updates),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();
  }

  test('la versión del código es la de pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final version = RegExp(
      r'^version: ([\d.]+)',
      multiLine: true,
    ).firstMatch(pubspec)![1];
    expect(AppConfig.appVersion, version);
  });

  test('compara las versiones por números', () {
    expect(release('1.10.0').isNewerThan('1.9.0'), isTrue);
    expect(release('1.1').isNewerThan('1.0.9'), isTrue);
    expect(release('1.0.0+7').isNewerThan('1.0.0'), isFalse);
    expect(release('1.0.0').isNewerThan('1.1.0'), isFalse);
    expect(release('').isNewerThan('1.0.0'), isFalse);
    expect(release('nueva').isNewerThan('1.0.0'), isFalse);
  });

  test('solo es obligatoria bajo la mínima y con enlace https', () {
    expect(release('1.2.0', min: '1.1.0').isRequiredFor('1.0.0'), isTrue);
    expect(release('1.2.0', min: '1.1.0').isRequiredFor('1.1.0'), isFalse);
    expect(release('1.2.0').isRequiredFor('1.0.0'), isFalse);
    for (final url in ['', 'http://x.example/a.apk', 'https://', 'descarga']) {
      expect(
        release('1.2.0', min: '1.1.0', url: url).isRequiredFor('1.0.0'),
        isFalse,
        reason: url,
      );
    }
  });

  test(
    'consulta la versión sin sesión y tolera un servidor anterior',
    () async {
      late http.Request sent;
      var status = 200;
      final api = AppReleaseApi(
        client: MockClient((request) async {
          sent = request;
          return http.Response(
            '{"version":"1.1.0","min_version":"","download_url":""}',
            status,
          );
        }),
      );
      expect((await api.latest())!.version, '1.1.0');
      expect(sent.url.path, endsWith('/mobile-app/version'));
      expect(sent.headers.containsKey('Authorization'), isFalse);
      status = 404;
      expect(await api.latest(), isNull);
    },
  );

  testWidgets('normal: aviso una sola vez por versión y se cierra solo', (
    tester,
  ) async {
    gateway.release = release('1.1.0');
    await openApp(tester);
    expect(find.text(notice), findsOneWidget);
    expect(find.text(required), findsNothing);

    await tester.pump(const Duration(seconds: 9));
    expect(find.text(notice), findsNothing);
    expect(updates.downloadUrl, isNotNull);

    await updates.check();
    await tester.pump();
    expect(find.text(notice), findsNothing);

    gateway.release = release('1.2.0');
    await updates.check();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text(notice));
    await tester.pump();
    expect(find.text(notice), findsNothing);
    expect(store.value, '1.2.0');
  });

  testWidgets('al día o sin señal no dice nada', (tester) async {
    gateway.release = release('1.0.0', min: '1.0.0');
    await openApp(tester);
    expect(find.text(notice), findsNothing);
    expect(updates.downloadUrl, isNull);

    gateway.offline = true;
    await updates.check();
    await tester.pump();
    expect(find.text(notice), findsNothing);
    expect(find.text(required), findsNothing);
  });

  testWidgets('revisa al volver a la app y cada cierto tiempo', (tester) async {
    await openApp(tester);
    expect(gateway.calls, 1);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump(const Duration(minutes: 11));
    expect(gateway.calls, 1);
    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump();
    expect(gateway.calls, 2);
    await tester.pump(const Duration(minutes: 5));
    expect(gateway.calls, 3);
  });

  testWidgets('urgente: bloquea la app, «Atrás» incluido, y abre la descarga', (
    tester,
  ) async {
    final opened = <Object?>[];
    var canOpen = false;
    mockLauncher(tester, (url) {
      opened.add(url);
      return canOpen;
    });
    gateway.release = release('1.2.0', min: '1.1.0');
    await openApp(tester);
    expect(find.text(required), findsOneWidget);
    expect(find.text(notice), findsNothing);

    await tester.tapAt(const Offset(5, 5));
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pump();
    expect(find.text(required), findsOneWidget);

    await tester.tap(find.text(required));
    await tester.pump();
    await tester.pump();
    expect(opened, ['https://descargas.example/core.apk']);
    expect(find.textContaining('No se pudo abrir la descarga'), findsOneWidget);

    canOpen = true;
    await tester.tap(find.text(required));
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('No se pudo abrir la descarga'), findsNothing);

    // Si se corrige la configuración, la app se libera sola.
    gateway.release = release('1.0.0');
    await updates.check();
    await tester.pump();
    expect(find.text(required), findsNothing);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('el botón de la pantalla principal avisa si no abre', (
    tester,
  ) async {
    mockLauncher(tester, (_) => false);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: UpdateSection(
            uri: Uri.parse('https://descargas.example/a.apk'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Actualizar'));
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('No se pudo abrir la descarga'), findsOneWidget);
  });
}

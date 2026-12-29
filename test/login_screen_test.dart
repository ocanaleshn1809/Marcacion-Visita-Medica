import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mercurius/app.dart';
import 'package:mercurius/core/theme/app_theme.dart';
import 'package:mercurius/core/theme/visitflow_loader.dart';
import 'package:mercurius/features/auth/presentation/auth_controller.dart';
import 'package:mercurius/features/auth/presentation/login_screen.dart';

import 'auth_controller_test.dart';

void main() {
  testWidgets('muestra la carga aunque el acceso se resuelva enseguida', (
    tester,
  ) async {
    final controller = AuthController(
      gateway: FakeAuthGateway(),
      sessionStore: MemorySessionStore(),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(MercuriusApp(authController: controller));
    await tester.pump(const Duration(milliseconds: 200));

    expect(controller.status, AuthStatus.guest);
    expect(find.byType(VisitFlowLoader), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);

    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(VisitFlowLoader), findsNothing);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('muestra validaciones cuando los campos están vacíos', (
    tester,
  ) async {
    final controller = AuthController(
      gateway: FakeAuthGateway(),
      sessionStore: MemorySessionStore(),
    );
    await controller.initialize();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: LoginScreen(controller: controller),
      ),
    );

    await tester.pump(const Duration(milliseconds: 700));

    expect(find.text('Core Visit Point'), findsOneWidget);
    expect(find.text('Registro de visitas médicas'), findsOneWidget);
    expect(find.text('Recordar usuario'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('loginButton')));
    await tester.tap(find.byKey(const Key('loginButton')));
    await tester.pump();

    expect(find.text('Ingresa tu correo electrónico.'), findsOneWidget);
    expect(find.text('Ingresa tu contraseña.'), findsOneWidget);
  });
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/theme/app_motion.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/flow_entrance.dart';
import 'core/theme/visitflow_loader.dart';
import 'features/auth/data/auth_api.dart';
import 'features/auth/data/session_store.dart';
import 'features/auth/presentation/auth_controller.dart';
import 'features/auth/presentation/login_screen.dart';
import 'features/home/presentation/home_screen.dart';
import 'features/update/data/app_release_api.dart';
import 'features/update/presentation/app_update_controller.dart';
import 'features/update/presentation/app_update_layer.dart';

class MercuriusApp extends StatefulWidget {
  const MercuriusApp({super.key, this.authController, this.updateController});

  /// Solo para pruebas; la app crea los suyos y siempre cierra el de versiones.
  final AuthController? authController;
  final AppUpdateController? updateController;

  @override
  State<MercuriusApp> createState() => _MercuriusAppState();
}

class _MercuriusAppState extends State<MercuriusApp> {
  static const _minimumLaunchTime = AppMotion.emphasis;
  late final AuthController _authController;
  late final bool _ownsController;
  late final AppUpdateController _updates;
  Timer? _launchTimer;
  bool _showLaunch = true;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.authController == null;
    _authController =
        widget.authController ??
        AuthController(
          gateway: AuthApi(),
          sessionStore: const SecureSessionStore(),
        );
    _authController.initialize();
    // Antes de crear MaterialApp: así atiende «Atrás» primero.
    _updates =
        widget.updateController ??
        AppUpdateController(
          gateway: AppReleaseApi(),
          store: const SecureAnnouncedVersionStore(),
        );
    _updates.start();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _launchTimer = Timer(_minimumLaunchTime, () {
        setState(() => _showLaunch = false);
      });
    });
  }

  @override
  void dispose() {
    _launchTimer?.cancel();
    if (_ownsController) _authController.dispose();
    _updates.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Core Visit Point',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      locale: const Locale('es'),
      supportedLocales: const [Locale('es')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: AppUpdateLayer(controller: _updates, child: child!),
      ),
      home: ListenableBuilder(
        listenable: _authController,
        builder: (context, _) {
          if (_showLaunch) return const _LaunchScreen();
          return switch (_authController.status) {
            AuthStatus.initializing => const _LaunchScreen(),
            AuthStatus.authenticated => _ScreenEntrance(
              key: const ValueKey('home'),
              child: HomeScreen(controller: _authController, updates: _updates),
            ),
            // El acceso se queda claro, como en Interactive Core.
            _ => _ScreenEntrance(
              key: const ValueKey('login'),
              child: Theme(
                data: AppTheme.light,
                child: LoginScreen(controller: _authController),
              ),
            ),
          };
        },
      ),
    );
  }
}

/// Fundido corto al cambiar de pantalla, sin dejar un fondo vacío.
class _ScreenEntrance extends StatelessWidget {
  const _ScreenEntrance({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Theme.of(context).scaffoldBackgroundColor,
    child: FlowEntrance(duration: AppMotion.screen, distance: 0, child: child),
  );
}

class _LaunchScreen extends StatelessWidget {
  const _LaunchScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: VisitFlowLoader(label: 'Cargando Core Visit Point')),
    );
  }
}

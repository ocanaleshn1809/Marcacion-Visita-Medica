import 'package:flutter/foundation.dart';

import '../data/auth_api.dart';
import '../data/session_store.dart';
import '../domain/auth_models.dart';

enum AuthStatus {
  initializing,
  guest,
  submitting,
  selectingUnit,
  authenticated,
}

class AuthController extends ChangeNotifier {
  AuthController({required this.gateway, required this.sessionStore});

  final AuthGateway gateway;
  final SessionStore sessionStore;

  AuthStatus status = AuthStatus.initializing;
  UserSession? session;
  List<UnitAccess> availableUnits = const [];
  String? errorMessage;
  String? rememberedEmail;
  String? _temporaryToken;
  String? _temporaryRefreshToken;
  String? _pendingEmail;
  bool _pendingRememberUser = false;

  /// La sesión está guardada en el teléfono («Recordar usuario»).
  bool _isStored = false;
  Future<String?>? _renewal;

  /// Cambia con cada inicio de sesión, no al renovarla.
  int sessionId = 0;

  /// El servidor rechazó la sesión abierta; falta que el usuario lo confirme.
  bool isSessionExpired = false;

  bool get isBusy => status == AuthStatus.submitting;

  Future<void> initialize() async {
    try {
      final storedData = await Future.wait<Object?>([
        sessionStore.read(),
        sessionStore.readRememberedEmail(),
      ]);
      session = storedData[0] as UserSession?;
      _isStored = session != null;
      rememberedEmail = storedData[1] as String?;
      status = session == null ? AuthStatus.guest : AuthStatus.authenticated;
    } catch (_) {
      status = AuthStatus.guest;
    }
    notifyListeners();
  }

  Future<bool> signIn({
    required String email,
    required String password,
    bool rememberUser = false,
  }) async {
    errorMessage = null;
    _pendingEmail = email.trim();
    _pendingRememberUser = rememberUser;
    status = AuthStatus.submitting;
    notifyListeners();
    try {
      final result = await gateway.login(
        email: _pendingEmail!,
        password: password,
      );
      if (result.requiresUnitSelection || result.units.length > 1) {
        _temporaryToken = result.accessToken;
        _temporaryRefreshToken = result.refreshToken;
        availableUnits = result.units;
        status = AuthStatus.selectingUnit;
        notifyListeners();
        return true;
      }

      final access = result.units.firstOrNull;
      await _completeSession(
        UserSession(
          accessToken: result.accessToken,
          refreshToken: result.refreshToken,
          activeUnit: access?.unitCode,
          activeRole: access?.roleCode,
          roleName: access?.roleName,
        ),
      );
      return true;
    } on AuthException catch (error) {
      errorMessage = error.message;
    } catch (error) {
      if (kDebugMode)
        debugPrint('[Mercurius/Auth] signIn: ${error.runtimeType}');
      errorMessage = 'No fue posible iniciar sesión.';
    }
    status = AuthStatus.guest;
    _pendingEmail = null;
    _pendingRememberUser = false;
    notifyListeners();
    return false;
  }

  Future<bool> chooseUnit(UnitAccess access) async {
    final token = _temporaryToken;
    if (token == null) return false;
    errorMessage = null;
    status = AuthStatus.submitting;
    notifyListeners();
    try {
      final result = await gateway.selectUnit(
        temporaryToken: token,
        refreshToken: _temporaryRefreshToken,
        access: access,
      );
      await _completeSession(
        UserSession(
          accessToken: result.accessToken,
          refreshToken: result.refreshToken,
          activeUnit: result.activeUnit,
          activeRole: result.activeRole,
          roleName: access.roleName,
        ),
      );
      return true;
    } on AuthException catch (error) {
      errorMessage = error.message;
      status = AuthStatus.selectingUnit;
      notifyListeners();
      return false;
    }
  }

  /// [accessToken] es el que rechazó el servidor: una respuesta atrasada de
  /// una sesión anterior no debe cerrar la actual.
  void expireSession(String accessToken) {
    if (isSessionExpired || session?.accessToken != accessToken) return;
    isSessionExpired = true;
    notifyListeners();
  }

  /// Token vigente después de que el servidor rechazó [rejected], o null si
  /// la sesión ya no se puede renovar. Sin conexión lanza [AuthException] y
  /// la sesión sigue abierta.
  Future<String?> renewSession(String rejected, {required int sessionId}) {
    final current = session;
    if (current == null || sessionId != this.sessionId || isSessionExpired) {
      return Future.value();
    }
    // Otra petición ya la renovó.
    if (current.accessToken != rejected) {
      return Future.value(current.accessToken);
    }
    return _renewal ??= _renew(current).whenComplete(() => _renewal = null);
  }

  Future<String?> _renew(UserSession current) async {
    final refreshToken = current.refreshToken;
    if (refreshToken == null) {
      expireSession(current.accessToken);
      return null;
    }
    final SessionTokens tokens;
    try {
      tokens = await gateway.refresh(refreshToken);
    } on AuthException catch (error) {
      if (!error.isRejected) rethrow;
      expireSession(current.accessToken);
      return null;
    }
    // Cerró sesión mientras se renovaba.
    if (!identical(session, current)) return null;
    final renewed = current.renewedWith(tokens);
    session = renewed;
    if (_isStored) {
      try {
        await sessionStore.save(renewed);
      } catch (_) {
        // La sesión abierta sigue sirviendo aunque no se pueda guardar.
      }
    }
    return renewed.accessToken;
  }

  /// Vuelve al inicio de sesión. No avisa al servidor: el token ya no sirve.
  Future<void> closeExpiredSession() async {
    try {
      await sessionStore.clear();
    } catch (_) {
      // Aunque quede guardada, el servidor la volverá a rechazar.
    }
    _resetToGuest();
  }

  Future<void> signOut() async {
    final current = session;
    if (current != null) {
      try {
        await gateway.logout(
          current.accessToken,
          refreshToken: current.refreshToken,
        );
      } catch (_) {
        // La sesión local debe cerrarse aunque el servidor no responda.
      }
    }
    await sessionStore.clear();
    _resetToGuest();
  }

  void _resetToGuest() {
    session = null;
    isSessionExpired = false;
    _isStored = false;
    availableUnits = const [];
    _temporaryToken = null;
    _temporaryRefreshToken = null;
    _pendingEmail = null;
    _pendingRememberUser = false;
    errorMessage = null;
    status = AuthStatus.guest;
    notifyListeners();
  }

  Future<void> _completeSession(UserSession value) async {
    final email = _pendingRememberUser ? _pendingEmail : null;
    _isStored = _pendingRememberUser;
    try {
      if (_pendingRememberUser) {
        await sessionStore.save(value);
      } else {
        await sessionStore.clear();
      }
      await sessionStore.saveRememberedEmail(email);
      rememberedEmail = email;
    } catch (error) {
      rememberedEmail = null;
      if (kDebugMode) {
        debugPrint('[Mercurius/Auth] session storage: ${error.runtimeType}');
      }
    }
    session = value;
    sessionId++;
    _temporaryToken = null;
    _temporaryRefreshToken = null;
    _pendingEmail = null;
    _pendingRememberUser = false;
    availableUnits = const [];
    status = AuthStatus.authenticated;
    notifyListeners();
  }
}

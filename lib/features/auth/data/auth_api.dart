import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../../core/config/app_config.dart';
import '../domain/auth_models.dart';

abstract interface class AuthGateway {
  Future<LoginResult> login({required String email, required String password});

  Future<SelectedUnitResult> selectUnit({
    required String temporaryToken,
    required String? refreshToken,
    required UnitAccess access,
  });

  /// Pide otro token de acceso. Si el servidor ya no acepta [refreshToken],
  /// lanza un [AuthException] con `isRejected`.
  Future<SessionTokens> refresh(String refreshToken);

  Future<void> logout(String accessToken, {String? refreshToken});
}

class AuthApi implements AuthGateway {
  AuthApi({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      _baseUrl = (baseUrl ?? AppConfig.apiBaseUrl).replaceAll(
        RegExp(r'/$'),
        '',
      );

  final http.Client _client;
  final String _baseUrl;

  @override
  Future<LoginResult> login({
    required String email,
    required String password,
  }) async {
    final (response, refreshToken) = await _post(
      '/auth/login',
      body: {'email': email, 'password': password},
    );
    final LoginResult result;
    try {
      result = LoginResult.fromJson(response, refreshToken: refreshToken);
    } on TypeError {
      _debugLog('POST /auth/login: formato de acceso inesperado');
      throw const AuthException(
        'El servidor devolvió datos de acceso inválidos.',
      );
    }
    if (result.accessToken.isEmpty) {
      throw const AuthException('El servidor no devolvió un token de acceso.');
    }
    return result;
  }

  @override
  Future<SelectedUnitResult> selectUnit({
    required String temporaryToken,
    required String? refreshToken,
    required UnitAccess access,
  }) async {
    final (response, renewed) = await _post(
      '/auth/select-unit/',
      token: temporaryToken,
      refreshToken: refreshToken,
      body: {'unit_code': access.unitCode, 'role_code': access.roleCode},
    );
    final result = SelectedUnitResult.fromJson(
      response,
      refreshToken: renewed ?? refreshToken,
    );
    if (result.accessToken.isEmpty) {
      throw const AuthException('No se pudo activar el espacio de trabajo.');
    }
    return result;
  }

  @override
  Future<SessionTokens> refresh(String refreshToken) async {
    final (response, renewed) = await _post(
      '/auth/refresh',
      refreshToken: refreshToken,
      body: const {},
    );
    final accessToken = response['access_token'];
    if (accessToken is! String || accessToken.isEmpty) {
      throw const AuthException('No se pudo renovar la sesión.');
    }
    return (accessToken: accessToken, refreshToken: renewed);
  }

  @override
  Future<void> logout(String accessToken, {String? refreshToken}) async {
    await _post(
      '/auth/logout',
      token: accessToken,
      refreshToken: refreshToken,
      body: const {},
    );
  }

  /// Respuesta y token de renovación, que el servidor maneja como cookie.
  Future<(Map<String, dynamic>, String?)> _post(
    String path, {
    required Map<String, dynamic> body,
    String? token,
    String? refreshToken,
  }) async {
    try {
      final response = await _client
          .post(
            Uri.parse('$_baseUrl$path'),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              if (token != null) 'Authorization': 'Bearer $token',
              if (refreshToken != null) 'Cookie': 'refresh_token=$refreshToken',
            },
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 20));

      final decoded = response.bodyBytes.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;

      _debugLog('POST $path -> HTTP ${response.statusCode}');

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw AuthException(
          _errorMessage(decoded),
          isRejected: response.statusCode == 401,
        );
      }
      return (decoded, _refreshCookie(response));
    } on AuthException {
      rethrow;
    } on FormatException {
      throw const AuthException('El servidor devolvió una respuesta inválida.');
    } catch (error) {
      _debugLog('POST $path sin respuesta: ${error.runtimeType}');
      throw const AuthException(
        'No se pudo conectar con el servidor. Revisa tu conexión.',
      );
    }
  }

  static String? _refreshCookie(http.Response response) => RegExp(
    r'(?:^|[,\s])refresh_token=([^;,\s]+)',
  ).firstMatch(response.headers['set-cookie'] ?? '')?[1];

  String _errorMessage(Map<String, dynamic> response) {
    for (final key in [
      'detail',
      'error',
      'non_field_errors',
      'email',
      'password',
    ]) {
      final value = response[key];
      final messages = value is List ? value : [value];
      for (final message in messages.whereType<String>()) {
        if (message.trim().isNotEmpty) return message.trim();
      }
    }
    return 'No fue posible completar la solicitud.';
  }

  void _debugLog(String message) {
    if (kDebugMode) debugPrint('[Mercurius/Auth] $message');
  }
}

class AuthException implements Exception {
  const AuthException(this.message, {this.isRejected = false});

  final String message;

  /// El servidor respondió que la sesión no es válida.
  final bool isRejected;

  @override
  String toString() => message;
}

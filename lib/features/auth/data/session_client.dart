import 'package:http/http.dart' as http;

import '../presentation/auth_controller.dart';
import 'auth_api.dart';

/// Envía cada petición con el token vigente. Si el servidor lo rechaza,
/// renueva la sesión y repite la petición una vez: un 401 llega antes de
/// procesar nada, así que repetirla no duplica datos.
class SessionClient extends http.BaseClient {
  SessionClient(this._auth, {http.Client? inner})
    : _inner = inner ?? http.Client(),
      _sessionId = _auth.sessionId;

  final AuthController _auth;
  final http.Client _inner;

  /// Una respuesta atrasada no debe usar la sesión de quien entró después.
  final int _sessionId;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final token = _auth.session?.accessToken;
    if (token == null ||
        _auth.sessionId != _sessionId ||
        request is! http.Request) {
      return _inner.send(request);
    }
    final response = await _inner.send(_copy(request, token));
    if (response.statusCode != 401) return response;

    final String? renewed;
    try {
      renewed = await _auth.renewSession(token, sessionId: _sessionId);
    } on AuthException catch (error) {
      throw http.ClientException(error.message, request.url);
    }
    if (renewed == null) return response;
    await response.stream.drain<void>();
    final retried = await _inner.send(_copy(request, renewed));
    if (retried.statusCode == 401) _auth.expireSession(renewed);
    return retried;
  }

  http.Request _copy(http.Request request, String token) =>
      http.Request(request.method, request.url)
        ..headers.addAll(request.headers)
        ..headers['Authorization'] = 'Bearer $token'
        ..bodyBytes = request.bodyBytes;

  @override
  void close() => _inner.close();
}

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mercurius/features/auth/data/auth_api.dart';

void main() {
  test('muestra el error de validación del inicio de sesión', () async {
    final client = MockClient((_) async {
      return http.Response.bytes(
        utf8.encode(
          jsonEncode({
            'non_field_errors': ['Credenciales inválidas'],
          }),
        ),
        400,
        headers: {'content-type': 'application/json'},
      );
    });
    addTearDown(client.close);
    final api = AuthApi(client: client, baseUrl: 'https://example.test');

    await expectLater(
      api.login(email: 'visitador@example.test', password: 'incorrecta'),
      throwsA(
        isA<AuthException>().having(
          (error) => error.message,
          'message',
          'Credenciales inválidas',
        ),
      ),
    );
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mercurius/features/visits/data/visit_api.dart';

void main() {
  test('pide todas las visitas del rango, no solo las primeras 10', () async {
    late Uri url;
    final api = VisitApi(
      client: MockClient((request) async {
        url = request.url;
        return http.Response('{"results": []}', 200);
      }),
      baseUrl: 'https://example.test',
    );

    await api.getVisits(
      accessToken: 't',
      start: DateTime(2026, 12, 29),
      end: DateTime(2027, 1, 3),
    );

    expect(url.queryParameters, {
      'start': '2026-12-29',
      'end': '2027-01-03',
      'page_size': '500',
    });
  });
}

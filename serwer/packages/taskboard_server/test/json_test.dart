// Plik: packages/taskboard_server/test/json_test.dart
import 'dart:convert';

import 'package:taskboard_server/src/http/json.dart';
import 'package:test/test.dart';

void main() {
  test('jsonResponse zawsze ustawia content-type z kodowaniem', () async {
    final response = jsonResponse({'title': 'Zażółć gęślą jaźń'});

    expect(response.statusCode, 200);
    expect(response.headers['content-type'], jsonContentType);
    expect(jsonDecode(await response.readAsString()), {
      'title': 'Zażółć gęślą jaźń',
    });
  });

  test('status i dodatkowe nagłówki', () {
    final response = jsonResponse(
      {'id': 1},
      statusCode: 201,
      headers: {'location': '/api/tasks/1', 'content-type': 'text/html'},
    );

    expect(response.statusCode, 201);
    expect(response.headers['location'], '/api/tasks/1');
    expect(response.headers['content-type'], jsonContentType);
  });
}

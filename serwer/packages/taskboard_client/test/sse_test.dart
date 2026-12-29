// Plik: packages/taskboard_client/test/sse_test.dart
import 'dart:convert';

import 'package:taskboard_client/src/sse.dart';
import 'package:test/test.dart';

void main() {
  test(
    'parseSse: pola, komentarze, wiele linii data, podział na porcje',
    () async {
      const text =
          'retry: 3000\n\n'
          ': ping\n\n'
          'id: 7\nevent: taskChanged\ndata: {"tytuł":"Żółty ser"}\n\n'
          'data: linia 1\ndata: linia 2\n\n';
      // Porcje po 5 bajtów: linie i znaki UTF-8 bywają przecięte w połowie.
      final bytes = utf8.encode(text);
      final chunks = [
        for (var i = 0; i < bytes.length; i += 5)
          bytes.sublist(i, i + 5 > bytes.length ? bytes.length : i + 5),
      ];
      final events = await parseSse(Stream.fromIterable(chunks)).toList();
      expect(events, [
        (id: '7', event: 'taskChanged', data: '{"tytuł":"Żółty ser"}'),
        (id: '7', event: 'message', data: 'linia 1\nlinia 2'),
      ]);
    },
  );
}

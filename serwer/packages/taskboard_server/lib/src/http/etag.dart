// Plik: packages/taskboard_server/lib/src/http/etag.dart
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:shelf/shelf.dart';

/// Większych odpowiedzi nie wczytujemy do pamięci tylko po to, żeby policzyć
/// skrót: pliki idą dalej strumieniem, bez znacznika.
const maxEtagBytes = 1024 * 1024;

/// Warunkowy GET: dodaje do udanych odpowiedzi na `GET` nagłówek `etag`
/// (skrót treści) i odpowiada `304 Not Modified`, gdy klient przysłał
/// w `if-none-match` ten sam znacznik.
Middleware conditionalGet() {
  return (Handler inner) {
    return (Request request) async {
      final response = await inner(request);
      if (request.method != 'GET' ||
          response.statusCode != 200 ||
          // Strumień zdarzeń (moduł 5.5) nie ma końca: czekanie na całą
          // treść, żeby policzyć skrót, zawiesiłoby odpowiedź na zawsze.
          response.mimeType == 'text/event-stream' ||
          (response.contentLength ?? 0) > maxEtagBytes) {
        return response;
      }
      final buffer = BytesBuilder(copy: false);
      await response.read().forEach(buffer.add);
      final bytes = buffer.takeBytes();
      final etag = 'W/"${sha256.convert(bytes).toString().substring(0, 16)}"';
      if (_matches(request.headers['if-none-match'], etag)) {
        return Response.notModified(headers: {'etag': etag});
      }
      return response.change(body: bytes, headers: {'etag': etag});
    };
  };
}

bool _matches(String? ifNoneMatch, String etag) {
  if (ifNoneMatch == null) return false;
  return ifNoneMatch == '*' ||
      ifNoneMatch.split(',').map((tag) => tag.trim()).contains(etag);
}

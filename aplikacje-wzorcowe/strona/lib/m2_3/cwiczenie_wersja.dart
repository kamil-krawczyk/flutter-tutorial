import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../wspolne/aplikacja.dart';
import 'api_tablicy.dart';
import 'siec.dart';

/// Dokleja nagłówek x-app-version do każdego zapytania.
class KlientZWersja extends http.BaseClient {
  KlientZWersja(this._wewnetrzny, this.wersja);

  final http.Client _wewnetrzny;
  final String wersja;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers['x-app-version'] = wersja;
    return _wewnetrzny.send(request);
  }

  @override
  void close() => _wewnetrzny.close();
}

void main() {
  runApp(
    ProviderScope(
      overrides: [
        klientHttpProvider.overrideWith((ref) {
          final klient = KlientZWersja(http.Client(), '1.0.0');
          ref.onDispose(klient.close);
          return klient;
        }),
      ],
      child: const AplikacjaPrzykladu(ekran: EkranSieci()),
    ),
  );
}

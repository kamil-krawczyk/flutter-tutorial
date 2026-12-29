import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tablica/dane/baza.dart';
import 'package:tablica/dane/polaczenie.dart';
import 'package:tablica/l10n/app_localizations.dart';
import 'package:tablica/wspolne/motyw.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'kanal_testowy.dart';

/// Nadpisanie połączenia: zamiast sieci MockClient z funkcją [obsluga].
/// Bez [kanal] kanał na żywo łączy się, ale serwer nic przez niego nie mówi.
Override polaczenieTestowe(
  MockClientHandler obsluga, {
  WebSocketChannel Function(Uri)? kanal,
}) => polaczenieProvider.overrideWithValue((
  klient: MockClient(obsluga),
  otworzKanal: kanal ?? (_) => KanalTestowy((_, _) {}),
));

/// Baza w pamięci zamiast pliku na dysku: każdy test zaczyna od pustej.
Override bazaTestowa() => bazaProvider.overrideWith((ref) {
  final baza = BazaTablicy(NativeDatabase.memory());
  ref.onDispose(baza.close);
  return baza;
});

/// Rozbiera drzewo widgetów przed końcem testu. Drift zamyka strumień
/// zapytania dopiero w następnym obiegu pętli zdarzeń (Timer.run), a test
/// widgetu nie może skończyć się z czekającym minutnikiem.
Future<void> rozbierz(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(Duration.zero);
}

/// Odpowiedź JSON jak z prawdziwego serwera: z charset, bo bez niego
/// http.Response koduje treść jako Latin-1 (moduł 9.2 backendu).
http.Response odpowiedzJson(Object? tresc, [int status = 200]) => http.Response(
  jsonEncode(tresc),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

/// Błąd w formacie Problem Details, jak z prawdziwego serwera. [bledy]:
/// pola z błędami walidacji (422), np. `{'title': 'nie może być puste'}`.
http.Response odpowiedzProblem(
  int status,
  String tytul, {
  String typ = 'about:blank',
  Map<String, String> bledy = const {},
}) => http.Response(
  jsonEncode({
    'type': typ,
    'title': tytul,
    'status': status,
    'errors': [
      for (final MapEntry(:key, :value) in bledy.entries)
        {'field': key, 'message': value},
    ],
  }),
  status,
  headers: {'content-type': 'application/problem+json; charset=utf-8'},
);

/// Pojedynczy ekran w MaterialApp z tłumaczeniami i motywem aplikacji.
Widget ramaTestu(Widget ekran) => MaterialApp(
  theme: motyw(Brightness.light),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: ekran,
);

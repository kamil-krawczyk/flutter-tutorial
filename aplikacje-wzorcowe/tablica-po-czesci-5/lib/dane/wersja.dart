import 'package:http/http.dart' as http;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'wersja.g.dart';

/// Czy serwer odrzucił tę wersję aplikacji (426). Raz ustawione zostaje
/// do końca działania: pomoże tylko nowsza wersja.
@Riverpod(keepAlive: true)
class WymaganaAktualizacja extends _$WymaganaAktualizacja {
  @override
  bool build() => false;

  void zglos() => state = true;
}

/// Klient HTTP, który przepuszcza wszystko bez zmian, ale zauważa
/// odpowiedź 426, z któregokolwiek ekranu by przyszła.
class KlientSprawdzajacyWersje extends http.BaseClient {
  KlientSprawdzajacyWersje(this._wewnetrzny, {required this.przyOdrzuceniu});

  final http.Client _wewnetrzny;
  final void Function() przyOdrzuceniu;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest zapytanie) async {
    final odpowiedz = await _wewnetrzny.send(zapytanie);
    if (odpowiedz.statusCode == 426) przyOdrzuceniu();
    return odpowiedz;
  }
}

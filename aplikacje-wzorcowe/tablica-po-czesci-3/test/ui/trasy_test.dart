import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tablica/sesja/sesja.dart';
import 'package:tablica/ui/nawigacja/trasy.dart';

String? dokad(AsyncValue<StanSesji> sesja, String adres) =>
    przekierowanie(sesja, Uri.parse(adres));

void main() {
  const ala = AsyncData<StanSesji>(Zalogowany('ala@example.com'));
  const brak = AsyncData<StanSesji>(BrakSesji());
  const wygasla = AsyncData<StanSesji>(SesjaWygasla());
  const wczytywanie = AsyncLoading<StanSesji>();

  test('sesja się wczytuje: ekran startu, cel zapamiętany', () {
    expect(dokad(wczytywanie, '/projekty/1'), '/start?dalej=%2Fprojekty%2F1');
    expect(dokad(wczytywanie, '/start?dalej=%2Fprojekty%2F1'), isNull);
  });

  test('bez sesji: logowanie, z celem', () {
    expect(dokad(brak, '/projekty/1'), '/logowanie?dalej=%2Fprojekty%2F1');
    expect(dokad(wygasla, '/projekty'), '/logowanie?dalej=%2Fprojekty');
    expect(
      dokad(brak, '/start?dalej=%2Fprojekty%2F1'),
      '/logowanie?dalej=%2Fprojekty%2F1',
    );
    expect(dokad(brak, '/logowanie'), isNull);
    expect(dokad(brak, '/logowanie/serwer'), isNull);
  });

  test('zalogowany: z logowania do celu, inne adresy bez zmian', () {
    expect(dokad(ala, '/logowanie?dalej=%2Fprojekty%2F1'), '/projekty/1');
    expect(dokad(ala, '/logowanie'), '/projekty');
    expect(dokad(ala, '/start'), '/projekty');
    expect(dokad(ala, '/projekty/1'), isNull);
    // Cel spoza aplikacji jest ignorowany.
    expect(dokad(ala, '/logowanie?dalej=https://zly.example'), '/projekty');
    expect(dokad(ala, '/logowanie?dalej=//zly.example'), '/projekty');
  });

  test('ustawienia: z sesją i bez niej, po wczytaniu sesji', () {
    expect(dokad(brak, '/ustawienia'), isNull);
    expect(dokad(ala, '/ustawienia'), isNull);
    expect(dokad(wczytywanie, '/ustawienia'), '/start?dalej=%2Fustawienia');
  });

  test('błąd wczytywania sesji: jak bez sesji', () {
    final blad = AsyncError<StanSesji>(Exception('magazyn'), StackTrace.empty);
    expect(dokad(blad, '/projekty'), '/logowanie?dalej=%2Fprojekty');
  });
}

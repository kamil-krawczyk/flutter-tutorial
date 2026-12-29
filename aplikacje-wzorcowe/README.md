# Aplikacje wzorcowe

Gotowe projekty w stanie po kolejnych częściach, razem z kompletem testów. Moduły pokazują tylko wybrane testy, więc u ciebie `flutter test` pokaże mniejsze liczby niż w tekście. Liczby z tekstu odpowiadają projektom z tego katalogu.

Używaj ich do porównania, gdy twoja aplikacja zachowuje się inaczej, albo jako punktu startu, jeśli zaczynasz od projektu danej części.

| Katalog | Stan po | Testy |
|---------|---------|-------|
| `stan/` | [części 2](../README.md#część-2-stan-aplikacji-z-riverpodem), aplikacja `stan` z modułów o Riverpodzie | 97 |
| `jezyki_i_motywy/` | części 3 | 398 |
| `pulpit/` | części 4 | 147 |
| `strona/` | części 5 | 49 |
| `tablica-po-czesci-3/` | [projektu części 3](../03-jezyki-i-motywy/03-projekt/01-ustawienia-tablicy.md), start projektu części 4 | 170 |
| `tablica-po-czesci-4/` | [projektu części 4](../04-desktop/05-projekt/01-tablica-na-pulpicie.md), start projektu części 5 | 184 |
| `tablica-po-czesci-5/` | [projektu części 5](../05-web/04-projekt/01-tablica-w-przegladarce.md) | 197 |

Start projektu części 3, czyli `tablica` po części 2, leży w [tablica-wzorzec/](../tablica-wzorzec/README.md).

Projekty sprawdzone na macOS z Flutterem 3.50.2. Obrazy wzorcowe (goldeny) są tylko dla macOS; na innym systemie te testy są pomijane.

## Projekty samodzielne

`stan`, `jezyki_i_motywy`, `pulpit` i `strona` uruchamiasz w ich katalogu:

```console
$ flutter pub get
$ flutter gen-l10n
$ dart run build_runner build
$ flutter analyze
$ flutter test -j 2
```

Kod generowany (tłumaczenia, pliki `.g.dart` i `.freezed.dart`) nie leży w repozytorium, stąd dwa polecenia przed testami. `pulpit` ma kod w C i do testów potrzebuje kompilatora (na macOS wystarczą narzędzia wiersza poleceń Xcode).

## Aplikacja `tablica`

Korzysta z pakietów z katalogu [serwer/](../serwer/README.md), więc musi się znaleźć w tym samym workspace. Wybierz jeden z trzech katalogów i z katalogu `flutter-tutorial/` skopiuj go pod nazwą `tablica`:

```console
$ cp -r aplikacje-wzorcowe/tablica-po-czesci-3 serwer/packages/tablica
```

W `serwer/pubspec.yaml` dopisz pakiet do listy `workspace`:

```yaml
  - packages/tablica
```

Potem w `serwer/packages/tablica/`:

```console
$ flutter pub get
$ flutter gen-l10n
$ dart run build_runner build
$ flutter analyze
$ flutter test -j 2
```

## Pliki, których tu nie ma

Wersje webowe `strona` i `tablica` potrzebują w katalogu `web/` plików `sqlite3.wasm` i `drift_worker.js`. Testy w `flutter test` obywają się bez nich. Pobierz je przed uruchomieniem w przeglądarce, tak jak w [module 2.5 o Riverpodzie](../02-riverpod/02-aplikacja/05-offline.md).

## Licencje

Kod obejmuje [licencja tutorialu](../LICENSE). Fonty (Roboto i Noto Sans Arabic w `test/fonty/`, Noto Sans Arabic w `tablica-po-czesci-5/web/fonty/`) mają własne licencje, dołączone obok plików.

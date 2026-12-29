# Aplikacja `tablica`: wersja wzorcowa

To aplikacja kliencka w stanie po [części 2](../02-riverpod/04-projekt/01-klient-tablicy.md), razem z rozwiązaniem projektu i kompletem testów. Używaj jej na dwa sposoby:

- **do porównania**, gdy twoja aplikacja zachowuje się inaczej albo moduł zmienia plik, którego wersji nie jesteś pewien,
- **jako punktu startu** [projektu kończącego część 3](../03-jezyki-i-motywy/03-projekt/01-ustawienia-tablicy.md), jeśli część 2 nie jest jeszcze za tobą w całości. Projekty części [4](../04-desktop/05-projekt/01-tablica-na-pulpicie.md) i [5](../05-web/04-projekt/01-tablica-w-przegladarce.md) rozwijają dalej wynik poprzedniego projektu; gotowe punkty startu dla nich leżą w [aplikacjach wzorcowych](../aplikacje-wzorcowe/README.md).

Moduły części 2 pokazują tylko wybrane testy. Po module 2.4 starsze testy trzeba dopasowywać do nowego kodu i nie wszystkie te poprawki są w tekście. Tutaj testy są w wersji pasującej do końcowego kodu.

## Uruchamianie

Aplikacja korzysta z pakietów z katalogu [serwer/](../serwer/README.md) i musi się znaleźć w tym samym workspace, obok nich. Z katalogu `flutter-tutorial/`:

```console
$ cp -r tablica-wzorzec/tablica serwer/packages/
```

W `serwer/pubspec.yaml` dopisz pakiet do listy `workspace`:

```yaml
  - packages/tablica
```

Potem w `serwer/packages/tablica/` wygeneruj katalogi platform i kod:

```console
$ flutter create --empty --platforms macos,linux,web --org pl.tutorial --project-name tablica .
$ flutter pub get
$ flutter gen-l10n
$ dart run build_runner build
$ flutter analyze
$ flutter test -j 2
```

`flutter create` uzupełnia tylko brakujące pliki. Aplikacja na macOS potrzebuje jeszcze uprawnienia do połączeń sieciowych z [modułu 2.1](../02-riverpod/02-aplikacja/01-warstwy.md), a wersja webowa plików `sqlite3.wasm` i `drift_worker.js` z [modułu 2.5](../02-riverpod/02-aplikacja/05-offline.md).

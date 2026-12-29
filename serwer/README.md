# Serwer tablicy zadań

Gotowy backend dla [części 2 tutorialu](../README.md#część-2-stan-aplikacji-z-riverpodem) (stan aplikacji z Riverpodem) i dla modułów, które z niej korzystają. To workspace Darta, który krok po kroku powstaje w [części o backendzie tutorialu Darta](../../dart-tutorial/README.md#część-3-backend-dla-aplikacji-flutter), w postaci z końca tamtej części, razem z minimalną aplikacją Flutter z modułu 9.2. Jeśli chcesz wiedzieć, jak działa w środku, przejdź tamtą część. Do nauki stanu aplikacji nie jest to potrzebne.

## Co tu jest

| Katalog | Zawartość |
|---------|-----------|
| `packages/taskboard_shared` | Modele, walidacja, klient API i obserwator kanału na żywo. Z tego pakietu korzystają serwer i aplikacja. |
| `packages/taskboard_server` | Serwer HTTP i WebSocket z bazą SQLite: konta, tokeny, projekty z rolami, zadania z wersjami, załączniki, powiadomienia. |
| `packages/taskboard_client` | Klient wiersza poleceń. Zakładasz nim konta i dodajesz dane do ćwiczeń. |
| `packages/taskboard_idp` | Lokalny dostawca tożsamości OIDC do ćwiczeń i testów. Nie nadaje się do produkcji. |
| `packages/taskboard_app` | Minimalna aplikacja Flutter z modułu 9.2 (bez katalogów platform) i skrypt `tool/local_config.sh`, który zapisuje adres serwera i lokalne CA dla aplikacji łączącej się po HTTPS. Twoja aplikacja `tablica` z części 2 powstaje obok niej. |

## Uruchomienie

Potrzebujesz Fluttera 3.50 lub nowszego (workspace zawiera aplikację Flutter, więc sam Dart nie wystarczy). Skopiuj ten katalog poza repozytorium tutorialu pod nazwą `taskboard`, żeby twoje zmiany i dane nie mieszały się z tekstem. W katalogu, w którym leży repozytorium:

```console
$ cp -R flutter-tutorial/serwer taskboard
$ cd taskboard
$ flutter pub get
$ cd packages/taskboard_server
$ CORS_ORIGINS=http://localhost:8000 dart run bin/server.dart
```

Serwer słucha na `http://localhost:8080`, a dane zapisuje w `packages/taskboard_server/data/`. Sprawdzisz go poleceniem `curl http://localhost:8080/api/info`. Zmienna `CORS_ORIGINS` wpuszcza aplikację webową uruchomioną pod adresem `http://localhost:8000`.

Konta zakładasz klientem CLI. Pokazuje to [moduł 2.2](../02-riverpod/02-aplikacja/02-klient-rest.md).

Wariant z HTTPS (`bash tool/start_https.sh` w katalogu serwera) tworzy przy pierwszym uruchomieniu lokalne CA i certyfikat w `certs/`. Wymaga polecenia `openssl`, a skrypt `local_config.sh` także `jq`.

Aplikacji `taskboard_app` nie musisz uruchamiać. Jeśli chcesz, dodaj jej katalogi platform poleceniem `flutter create --platforms macos,linux,web --org pl.tutorial .` w katalogu `packages/taskboard_app`, a uprawnienia sieciowe na macOS ustaw jak w module 9.2 backendu.

## Testy

```console
$ cd taskboard/packages/taskboard_server
$ dart test
```

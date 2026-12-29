#!/bin/sh
# Kontrola tłumaczeń i wyglądu przed scaleniem zmian. Uruchom z katalogu
# projektu: sh tool/ci.sh
# Argumenty skryptu trafiają do flutter test, np. sh tool/ci.sh -j 2
set -e
flutter gen-l10n
dart run tool/generuj_pseudo.dart
dart run tool/sprawdz_arb.dart
flutter analyze
flutter test --exclude-tags golden "$@"
# Testy golden osobno: ich błąd to zmiana wyglądu, a nie logiki.
flutter test --tags golden "$@"
# Adresy z językiem w prawdziwej przeglądarce (web 4.1); na maszynie
# wirtualnej ten test jest pomijany (@TestOn('browser')).
flutter test --platform chrome test/web/adresy_test.dart

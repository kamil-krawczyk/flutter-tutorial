#!/bin/bash
# Kontrola i paczka notatnika jednym poleceniem: na macOS, w kontenerze
# z tool/linux.Containerfile i w CI (.github/workflows/ci.yml).
# Uruchamiaj z katalogu projektu:
#   tool/ci.sh            kontrola, potem paczka
#   tool/ci.sh kontrola   generatory, formatowanie, analiza, testy
#   tool/ci.sh paczka     build release i paczka (.dmg albo .deb)
set -euo pipefail

START=lib/m3_2/notatnik_z_ffi.dart
TRYB=${1:-wszystko}

krok() { printf '\n== %s\n' "$1"; }

kontrola() {
  krok "Tłumaczenia"
  flutter gen-l10n
  krok "Pliki z build_runner aktualne"
  dart run build_runner build --only-check
  krok "Formatowanie"
  # Bez plików *.g.dart: kod z generatorów zostaje taki, jak go zapisały.
  find lib test tool -name '*.dart' ! -name '*.g.dart' -print0 \
    | xargs -0 dart format --output=none --set-exit-if-changed
  krok "Analiza"
  flutter analyze
  krok "Testy"
  flutter test -j 2
}

paczka() {
  case $(uname -s) in
    Darwin)
      krok "Build macOS"
      flutter build macos -t "$START"
      krok "Obraz .dmg"
      tool/paczka_macos.sh
      ;;
    Linux)
      krok "Build Linux"
      flutter build linux -t "$START"
      krok "Paczka .deb"
      tool/paczka_deb.sh
      ;;
    *)
      echo "Nieobsługiwany system: $(uname -s)" >&2
      exit 1
      ;;
  esac
}

case $TRYB in
  kontrola | paczka | wszystko) ;;
  *) echo "Użycie: tool/ci.sh [kontrola|paczka]" >&2; exit 2 ;;
esac

# Pakiety na początku każdego trybu: kontrola i paczka mogą działać
# w osobnych kontenerach, a każdy nowy kontener ma pustą pamięć pakietów.
krok "Pakiety z pubspec.lock"
flutter pub get --enforce-lockfile

if [ "$TRYB" != paczka ]; then kontrola; fi
if [ "$TRYB" != kontrola ]; then paczka; fi

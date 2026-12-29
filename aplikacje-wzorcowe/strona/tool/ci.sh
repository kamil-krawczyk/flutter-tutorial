#!/bin/bash
# Kontrola i build strony jednym poleceniem: lokalnie i w CI
# (.github/workflows/ci.yml). Uruchamiaj z katalogu projektu:
#   tool/ci.sh            kontrola, potem build
#   tool/ci.sh kontrola   generatory, formatowanie, analiza, testy (VM i Chrome)
#   tool/ci.sh build      build release do build/web i próba serwera na nim
set -euo pipefail

START=lib/m3_2/pwa.dart
TRYB=${1:-wszystko}
PORT=${PORT:-8001}

krok() { printf '\n== %s\n' "$1"; }

kontrola() {
  krok "Tłumaczenia"
  flutter gen-l10n
  krok "Pliki z build_runner aktualne"
  dart run build_runner build --only-check
  krok "Formatowanie"
  find lib test tool -name '*.dart' ! -name '*.g.dart' -print0 \
    | xargs -0 dart format --output=none --set-exit-if-changed
  krok "Analiza"
  flutter analyze
  krok "Testy"
  tool/testy.sh
}

# Pobiera adres z serwera i sprawdza nagłówek odpowiedzi.
sprawdz() {
  echo "$1: $2"
  naglowki=$(curl -sSfI "http://localhost:$PORT$1")
  grep -qi "^$2" <<< "$naglowki"
}

build() {
  krok "Build web"
  flutter build web -t "$START" --no-web-resources-cdn --web-content-hash \
    --no-wasm-dry-run
  krok "Serwer jako plik wykonywalny"
  dart compile exe tool/serwer.dart -o build/serwer
  krok "Próba serwera na buildzie"
  build/serwer build/web "$PORT" &
  trap 'kill $!' EXIT
  for _ in $(seq 20); do
    curl -s -o /dev/null "http://localhost:$PORT/" && break
    sleep 0.5
  done
  main=$(grep -o 'main\.dart\.[0-9a-f]\{8\}\.js' build/web/flutter_bootstrap.js)
  sprawdz /przepis/zupa-dyniowa 'content-type: text/html'
  sprawdz /przepis/zupa-dyniowa 'cache-control: no-cache'
  sprawdz "/$main" 'cache-control: public, max-age=31536000, immutable'
  sprawdz /canvaskit/chromium/canvaskit.wasm 'content-type: application/wasm'
}

case $TRYB in
  kontrola | build | wszystko) ;;
  *) echo "Użycie: tool/ci.sh [kontrola|build]" >&2; exit 2 ;;
esac

krok "Pakiety z pubspec.lock"
flutter pub get --enforce-lockfile

if [ "$TRYB" != build ]; then kontrola; fi
if [ "$TRYB" != kontrola ]; then build; fi

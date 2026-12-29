#!/bin/bash
# Wszystkie testy projektu. Uruchamiaj z katalogu projektu: tool/testy.sh
# 1. flutter test: maszyna wirtualna Darta; pliki z @TestOn('browser') są pomijane.
# 2. flutter test --platform chrome: tylko pliki z @TestOn('browser').
set -euo pipefail

echo '== Testy w maszynie wirtualnej Darta'
flutter test -j 2

echo '== Testy w Chrome'
pliki=$(grep -rl --include='*_test.dart' "^@TestOn('browser')" test | sort)
if [ -z "$pliki" ]; then
  echo "Brak plików z @TestOn('browser')."
  exit 0
fi
# shellcheck disable=SC2086 # lista plików ma się rozdzielić na argumenty
flutter test --platform chrome $pliki

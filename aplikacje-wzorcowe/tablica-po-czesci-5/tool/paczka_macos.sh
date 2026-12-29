#!/bin/bash
# Buduje desktopową tablicę i pakuje ją do build/macos/tablica-WERSJA.dmg.
# Uruchom z katalogu projektu. Argumenty trafiają do flutter build, np.
#   tool/paczka_macos.sh --dart-define=TASKBOARD_SERVER=https://tablica.example.com
set -euo pipefail

flutter build macos -t lib/main_pulpit.dart "$@"

APP=build/macos/Build/Products/Release/tablica.app
PLIST="$APP/Contents/Info.plist"
WERSJA=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$PLIST")
DMG=build/macos/tablica-$WERSJA.dmg

# Uszkodzonego podpisu nie ma sensu pakować.
codesign --verify --deep --strict "$APP"

# Zawartość obrazu: aplikacja i skrót do /Applications.
SKLAD=$(mktemp -d)
trap 'rm -rf "$SKLAD"' EXIT
ditto "$APP" "$SKLAD/tablica.app"
ln -s /Applications "$SKLAD/Applications"

# UDZO: obraz tylko do odczytu, skompresowany.
hdiutil create -volname "tablica $WERSJA" -srcfolder "$SKLAD" \
  -format UDZO -ov "$DMG"

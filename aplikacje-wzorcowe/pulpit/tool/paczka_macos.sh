#!/bin/bash
# Pakuje zbudowaną aplikację do obrazu dysku build/macos/pulpit-WERSJA.dmg.
# Uruchamiaj z katalogu projektu po `flutter build macos`.
set -euo pipefail

APP=build/macos/Build/Products/Release/pulpit.app
PLIST="$APP/Contents/Info.plist"
WERSJA=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$PLIST")
DMG=build/macos/pulpit-$WERSJA.dmg

# Uszkodzonego podpisu nie ma sensu pakować.
codesign --verify --deep --strict "$APP"

# Zawartość obrazu: aplikacja i skrót do /Applications.
SKLAD=$(mktemp -d)
trap 'rm -rf "$SKLAD"' EXIT
ditto "$APP" "$SKLAD/pulpit.app"
ln -s /Applications "$SKLAD/Applications"

# UDZO: obraz tylko do odczytu, skompresowany.
hdiutil create -volname "pulpit $WERSJA" -srcfolder "$SKLAD" \
  -format UDZO -ov "$DMG"

#!/bin/bash
# Buduje desktopową tablicę i pakuje ją do build/linux/tablica_WERSJA_ARCH.deb.
# Uruchom na Debianie lub Ubuntu z katalogu projektu. Potrzebuje dpkg-dev
# i desktop-file-utils. Argumenty trafiają do flutter build, np.
#   tool/paczka_deb.sh --dart-define=TASKBOARD_SERVER=https://tablica.example.com
set -euo pipefail

flutter build linux -t lib/main_pulpit.dart "$@"

ID=pl.tutorial.tablica
ARCH=$(dpkg --print-architecture)
case $ARCH in
  amd64) BUNDLE=build/linux/x64/release/bundle ;;
  arm64) BUNDLE=build/linux/arm64/release/bundle ;;
  *) echo "Nieobsługiwana architektura: $ARCH" >&2; exit 1 ;;
esac

# Wersja z version.json zbudowanej aplikacji: 0.1.0 i numer 1 → 0.1.0-1.
JSON=$BUNDLE/data/flutter_assets/version.json
WERSJA=$(sed -n 's/.*"version":"\([^"]*\)".*/\1/p' "$JSON")
NUMER=$(sed -n 's/.*"build_number":"\([^"]*\)".*/\1/p' "$JSON")
DEB=build/linux/tablica_$WERSJA-${NUMER}_$ARCH.deb

desktop-file-validate linux/paczka/$ID.desktop

# Drzewo plików paczki, tak jak trafią do systemu.
SKLAD=$(mktemp -d)
trap 'rm -rf "$SKLAD"' EXIT
KORZEN=$SKLAD/debian/tablica
mkdir -p "$KORZEN/DEBIAN" "$KORZEN/opt" "$KORZEN/usr/bin"
cp -a "$BUNDLE" "$KORZEN/opt/tablica"
ln -s /opt/tablica/tablica "$KORZEN/usr/bin/tablica"
install -Dm644 linux/paczka/$ID.desktop \
  "$KORZEN/usr/share/applications/$ID.desktop"
install -Dm644 macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_256.png \
  "$KORZEN/usr/share/icons/hicolor/256x256/apps/$ID.png"

# Biblioteki systemowe, których potrzebują pliki ELF, zamienione na paczki.
printf 'Source: tablica\n\nPackage: tablica\nArchitecture: any\n' \
  > "$SKLAD/debian/control"
ZALEZNOSCI=$(cd "$SKLAD" && dpkg-shlibdeps -O --warnings=1 \
  debian/tablica/opt/tablica/tablica debian/tablica/opt/tablica/lib/*.so)
ZALEZNOSCI=${ZALEZNOSCI#shlibs:Depends=}

cat > "$KORZEN/DEBIAN/control" <<KONIEC
Package: tablica
Version: $WERSJA-$NUMER
Architecture: $ARCH
Maintainer: Autor Tablicy <tablica@example.com>
Installed-Size: $(du -sk "$KORZEN" | cut -f1)
Depends: $ZALEZNOSCI, libegl1, libgles2
Recommends: libgl1-mesa-dri
Section: utils
Priority: optional
Description: tablica zadań z tutoriali Fluttera
 Klient tablicy zadań: projekty, zadania bez sieci, menu, skróty,
 załączniki przeciągane z menedżera plików, ikona w zasobniku.
KONIEC

dpkg-deb --build --root-owner-group "$KORZEN" "$DEB"

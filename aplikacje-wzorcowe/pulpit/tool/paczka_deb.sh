#!/bin/bash
# Pakuje zbudowaną aplikację do paczki build/linux/pulpit_WERSJA_ARCH.deb.
# Uruchamiaj na Debianie lub Ubuntu z katalogu projektu po
# `flutter build linux`. Potrzebuje dpkg-dev i desktop-file-utils.
set -euo pipefail

ID=pl.tutorial.pulpit
ARCH=$(dpkg --print-architecture)
case $ARCH in
  amd64) BUNDLE=build/linux/x64/release/bundle ;;
  arm64) BUNDLE=build/linux/arm64/release/bundle ;;
  *) echo "Nieobsługiwana architektura: $ARCH" >&2; exit 1 ;;
esac

# Wersja z version.json zbudowanej aplikacji: 1.0.0 i numer 1 → 1.0.0-1.
JSON=$BUNDLE/data/flutter_assets/version.json
WERSJA=$(sed -n 's/.*"version":"\([^"]*\)".*/\1/p' "$JSON")
NUMER=$(sed -n 's/.*"build_number":"\([^"]*\)".*/\1/p' "$JSON")
DEB=build/linux/pulpit_$WERSJA-${NUMER}_$ARCH.deb

desktop-file-validate linux/paczka/$ID.desktop

# Drzewo plików paczki, tak jak trafią do systemu.
SKLAD=$(mktemp -d)
trap 'rm -rf "$SKLAD"' EXIT
KORZEN=$SKLAD/debian/pulpit
mkdir -p "$KORZEN/DEBIAN" "$KORZEN/opt" "$KORZEN/usr/bin"
cp -a "$BUNDLE" "$KORZEN/opt/pulpit"
ln -s /opt/pulpit/pulpit "$KORZEN/usr/bin/pulpit"
install -Dm644 linux/paczka/$ID.desktop \
  "$KORZEN/usr/share/applications/$ID.desktop"
install -Dm644 macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_256.png \
  "$KORZEN/usr/share/icons/hicolor/256x256/apps/$ID.png"

# Biblioteki systemowe, których potrzebują pliki ELF, zamienione na paczki.
printf 'Source: pulpit\n\nPackage: pulpit\nArchitecture: any\n' \
  > "$SKLAD/debian/control"
ZALEZNOSCI=$(cd "$SKLAD" && dpkg-shlibdeps -O --warnings=1 \
  debian/pulpit/opt/pulpit/pulpit debian/pulpit/opt/pulpit/lib/*.so)
ZALEZNOSCI=${ZALEZNOSCI#shlibs:Depends=}

cat > "$KORZEN/DEBIAN/control" <<EOF
Package: pulpit
Version: $WERSJA-$NUMER
Architecture: $ARCH
Maintainer: Autor Notatnika <notatnik@example.com>
Installed-Size: $(du -sk "$KORZEN" | cut -f1)
Depends: $ZALEZNOSCI, libegl1, libgles2
Recommends: libgl1-mesa-dri
Section: editors
Priority: optional
Description: notatnik z tutorialu Fluttera na desktop
 Edycja notatek tekstowych i Markdown: menu, skróty, przeciąganie
 plików, ikona w zasobniku.
EOF

dpkg-deb --build --root-owner-group "$KORZEN" "$DEB"

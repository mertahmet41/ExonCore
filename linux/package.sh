#!/usr/bin/env bash
set -euo pipefail
stage=$(mktemp -d)
root="$stage/pkg"
id=dev.exoncore.app
mkdir -p dist "$root"/{opt/exoncore,usr/bin,usr/share/applications,usr/share/icons/hicolor/scalable/apps,DEBIAN}
cp -a build/linux/x64/release/bundle/. "$root/opt/exoncore/"
tar -C "$root/opt" -czf dist/exoncore-linux-x64.tar.gz exoncore
ln -s /opt/exoncore/exoncore "$root/usr/bin/exoncore"
cp linux/icon.svg "$root/usr/share/icons/hicolor/scalable/apps/$id.svg"
cat > "$root/usr/share/applications/$id.desktop" <<EOF
[Desktop Entry]
Name=ExonCore
Exec=/opt/exoncore/exoncore
Icon=$id
Type=Application
Terminal=false
Categories=Game;Emulator;
EOF
cat > "$root/DEBIAN/control" <<EOF
Package: exoncore
Version: $(awk '/^version:/{print $2}' pubspec.yaml | cut -d+ -f1)
Architecture: amd64
Maintainer: ExonCore <mertahmet41@users.noreply.github.com>
Depends: libgtk-3-0t64 | libgtk-3-0, libwebkit2gtk-4.1-0, libegl1, libgl1, libgles2, libstdc++6, libc6 (>= 2.39), libpulse0, xdg-utils
Description: ExonCore desktop game library and emulator
EOF
dpkg-deb --root-owner-group --build "$root" dist/exoncore-linux-amd64.deb

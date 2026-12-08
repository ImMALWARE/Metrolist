#!/usr/bin/env bash
# Package a native Linux AppImage into a Debian .deb archive.

set -euo pipefail
shopt -s nullglob

artifact_dir="${1:?Pass the downloaded AppImage directory}"
deb_arch="${2:?Pass the Debian target architecture}"
output_deb="${3:?Pass the output .deb path}"
app_version="${APP_VERSION:?APP_VERSION is required}"

appimages=("$artifact_dir"/*.AppImage)
[[ ${#appimages[@]} -eq 1 ]] || {
  echo "Expected one native Linux AppImage in $artifact_dir, found ${#appimages[@]}" >&2
  exit 1
}

appimage="$(cd "$(dirname "${appimages[0]}")" && pwd)/$(basename "${appimages[0]}")"
chmod +x "$appimage"

work_dir="$(mktemp -d)"
trap 'rm -rf "$work_dir"' EXIT

(cd "$work_dir" && "$appimage" --appimage-extract >/dev/null)
root="$work_dir/squashfs-root"
pkg="$work_dir/pkg"

mkdir -p "$pkg/DEBIAN" "$pkg/opt/metrolist" "$pkg/usr/bin" \
  "$pkg/usr/share/applications" "$pkg/usr/share/icons/hicolor/512x512/apps"
cp -a "$root/bin" "$root/lib" "$pkg/opt/metrolist/"
ln -snf lib/native/resources "$pkg/opt/metrolist/resources"
ln -snf /opt/metrolist/bin/Metrolist "$pkg/usr/bin/metrolist"
sed 's|^Exec=.*|Exec=/opt/metrolist/bin/Metrolist %u|' "$root/Metrolist.desktop" \
  > "$pkg/usr/share/applications/Metrolist.desktop"
cp "$root/Metrolist.png" "$pkg/usr/share/icons/hicolor/512x512/apps/Metrolist.png"

deb_version="${app_version%%+*}"
[[ -n "$deb_version" ]] || {
  echo "Invalid APP_VERSION for Debian package: $app_version" >&2
  exit 1
}

cat > "$pkg/DEBIAN/control" <<EOF
Package: metrolist
Version: ${deb_version}
Section: sound
Priority: optional
Architecture: ${deb_arch}
Maintainer: Metrolist
Description: Metrolist YouTube Music desktop client (native)
EOF
chmod 0755 "$pkg/DEBIAN"
chmod 0644 "$pkg/DEBIAN/control" \
  "$pkg/usr/share/applications/Metrolist.desktop" \
  "$pkg/usr/share/icons/hicolor/512x512/apps/Metrolist.png"

dpkg-deb --build --root-owner-group "$pkg" "$output_deb"

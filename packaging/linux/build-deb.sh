#!/usr/bin/env bash
set -euo pipefail

bundle_dir="${1:?Usage: build-deb.sh <bundle-dir> <version> <architecture> <output-file>}"
package_version="${2:?Usage: build-deb.sh <bundle-dir> <version> <architecture> <output-file>}"
architecture="${3:?Usage: build-deb.sh <bundle-dir> <version> <architecture> <output-file>}"
output_file="${4:?Usage: build-deb.sh <bundle-dir> <version> <architecture> <output-file>}"
package_name=bitanon-authenticator
display_name='Bitanon Authenticator'

if [[ ! -x "$bundle_dir/authenticator" ]]; then
  echo "Flutter Linux executable not found in $bundle_dir" >&2
  exit 1
fi

if ! dpkg --validate-version "$package_version"; then
  echo "Invalid Debian package version: $package_version" >&2
  exit 1
fi

if [[ "$architecture" != amd64 && "$architecture" != arm64 ]]; then
  echo "Unsupported Debian package architecture: $architecture" >&2
  exit 1
fi

if [[ "$(dpkg --print-architecture)" != "$architecture" ]]; then
  echo "Requested $architecture package on a $(dpkg --print-architecture) runner" >&2
  exit 1
fi

package_root="$(mktemp -d)"
trap 'rm -rf "$package_root"' EXIT

mkdir -p \
  "$package_root/DEBIAN" \
  "$package_root/usr/bin" \
  "$package_root/usr/lib/$package_name" \
  "$package_root/usr/share/applications" \
  "$package_root/usr/share/icons/hicolor/512x512/apps"

cp -a "$bundle_dir/." "$package_root/usr/lib/$package_name/"
install -m 0644 web/icons/Icon-512.png \
  "$package_root/usr/share/icons/hicolor/512x512/apps/$package_name.png"

cat > "$package_root/usr/bin/$package_name" <<EOF
#!/bin/sh
exec /usr/lib/$package_name/authenticator "\$@"
EOF
chmod 0755 "$package_root/usr/bin/$package_name"

cat > "$package_root/usr/share/applications/$package_name.desktop" <<EOF
[Desktop Entry]
Name=$display_name
Comment=Local authenticator codes and encrypted vault backups
Exec=$package_name
Icon=$package_name
Terminal=false
Type=Application
Categories=Utility;Security;
StartupNotify=true
EOF

cat > "$package_root/DEBIAN/control" <<EOF
Package: $package_name
Version: $package_version
Section: utils
Priority: optional
Architecture: $architecture
Depends: libgtk-3-0 | libgtk-3-0t64, libsecret-1-0
Maintainer: Bitanon
Description: Local TOTP authenticator
 Authenticator codes and encrypted, portable vault backups.
EOF

mkdir -p "$(dirname "$output_file")"
dpkg-deb --build --root-owner-group "$package_root" "$output_file"

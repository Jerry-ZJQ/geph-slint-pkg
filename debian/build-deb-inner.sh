#!/bin/bash
# Build a Debian package containing the Geph Slint GUI plus the privileged
# manager (geph5) and engine (geph5-client), and register the manager as a systemd
# service on install. Runs INSIDE the Ubuntu 22.04 container that the top-level
# build-deb.bash sets up — run that instead of this directly.
# Result: ./output/geph-slint-deb-x64-<version>.deb

set -e

# This script lives in debian/, but every path below (submodules, flatpak/,
# output/) is relative to the repo root, so cd there.
cd "$(dirname "$(readlink -f "$0")")/.."

# Machine-local staging/caching helpers. The checkout (/app) may be shared with
# other build machines, so nothing below builds in it directly: sources are
# staged into $LOCAL_SRC (under /cache, see build-deb.bash) and compiled there.
. ./build-common.bash

# Get version using git describe
PACKAGE_NAME="geph-slint"
ARCHITECTURE="amd64"
MAINTAINER="Geph Team <contact@geph.io>"
DEPENDS="nftables, iproute2, polkitd, pkexec"
VERSION="${VERSION:-$(git describe --always)}"
VERSION=${VERSION#v}

OUTPUT="output"
mkdir -p "$OUTPUT"

# Create temporary working directory
WORK_DIR=$(mktemp -d)
trap 'rm -rf "$WORK_DIR" "$WORK_DIR.deb"' EXIT

# Create Debian package structure
mkdir -p "$WORK_DIR/DEBIAN"
mkdir -p "$WORK_DIR/usr/bin"
mkdir -p "$WORK_DIR/usr/share/applications"
mkdir -p "$WORK_DIR/usr/share/icons/hicolor/256x256/apps"

# Create control file
cat > "$WORK_DIR/DEBIAN/control" << EOF
Package: $PACKAGE_NAME
Version: $VERSION
Section: net
Priority: optional
Architecture: $ARCHITECTURE
Maintainer: $MAINTAINER
Depends: $DEPENDS
Description: Geph privacy and censorship circumvention client
 Geph is a privacy-focused VPN with advanced censorship circumvention features.
 This package contains the Geph Slint GUI, manager, and engine.
EOF

# Initialize only submodules that are missing (uninitialized ones are prefixed
# with '-' in `submodule status`). Deliberately do NOT `update` populated ones:
# that would hard-reset them to the pinned commit — clobbering in-tree dev work
# and racing other build machines that are reading the same shared checkout.
git submodule status --recursive 2>/dev/null \
    | awk '/^-/ {print $2}' \
    | while read -r sm; do
        echo ">> initializing missing submodule: $sm"
        git submodule update --init --recursive "$sm"
    done

# Stage the Slint GUI and Geph engine sources into the machine-local build root.
# Slint embeds its UI at compile time, so no Node.js or WebUI build is needed.
stage_sources

echo "Building gephgui-slint..."
( cd "$LOCAL_SRC/gephgui-slint" && cargo build --locked --release )
cp "$CARGO_TARGET_DIR/release/gephgui-slint" "$WORK_DIR/usr/bin/"

# Build the privileged manager (geph5) and engine (geph5-client) from the geph5
# submodule and install both side-by-side (geph5 resolves geph5-client as a sibling
# of its own executable).
echo "Building geph5 manager + engine..."
( cd "$LOCAL_SRC/geph5" && cargo build --locked --release -p geph5-app -p geph5-client --features geph5-client/aws_lambda )
cp "$CARGO_TARGET_DIR/release/geph5" "$WORK_DIR/usr/bin/"
cp "$CARGO_TARGET_DIR/release/geph5-client" "$WORK_DIR/usr/bin/"

# Create desktop file
cat > "$WORK_DIR/usr/share/applications/geph.desktop" << EOF
[Desktop Entry]
Type=Application
Name=Geph
Comment=Privacy and censorship circumvention tool
Exec=/usr/bin/gephgui-slint
Icon=geph
Terminal=false
Categories=Network;
EOF

# Copy icon (if available)
if [ -f "flatpak/icons/256x256/io.geph.GephGui.png" ]; then
  cp flatpak/icons/256x256/io.geph.GephGui.png "$WORK_DIR/usr/share/icons/hicolor/256x256/apps/geph.png"
fi

# postinst: register + start the privileged manager as a systemd service. Don't fail
# the install if systemd isn't running (e.g. building inside a container); the GUI
# offers to set it up via pkexec on first launch as a fallback.
cat > "$WORK_DIR/DEBIAN/postinst" << 'EOF'
#!/bin/bash
set -e
chmod +x /usr/bin/gephgui-slint /usr/bin/geph5 /usr/bin/geph5-client
if [ -d /run/systemd/system ]; then
  /usr/bin/geph5 register-manager || echo "geph5 register-manager failed; the GUI will retry on launch"
fi
EOF
chmod +x "$WORK_DIR/DEBIAN/postinst"

# prerm: tear the manager back down on removal, while the binary still exists.
cat > "$WORK_DIR/DEBIAN/prerm" << 'EOF'
#!/bin/bash
set -e
if [ "$1" = "remove" ] || [ "$1" = "purge" ]; then
  /usr/bin/geph5 unregister-manager || true
fi
EOF
chmod +x "$WORK_DIR/DEBIAN/prerm"

# Build the package into a local temp file, then publish it into the shared
# output/ via rename so other machines never sync a half-written .deb.
echo "Building Debian package..."
PACKAGE_FILE="$OUTPUT/geph-slint-linux-deb-x64-${VERSION}.deb"
dpkg-deb --build "$WORK_DIR" "$WORK_DIR.deb"
publish "$WORK_DIR.deb" "$PACKAGE_FILE"
rm -f "$WORK_DIR.deb"

echo "Debian package built: $PACKAGE_FILE"

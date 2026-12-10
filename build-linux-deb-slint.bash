#!/usr/bin/env bash
# Build the Geph Slint Debian package natively on Ubuntu 22.04 x86-64.
# No Docker, Node.js, npm, WebKit, or WebUI build tooling is used.
set -euo pipefail

cd "$(dirname "$(readlink -f "$0")")"

if [[ "$(uname -s)" != Linux ]] || ! grep -qi 'ubuntu' /etc/os-release; then
  echo "ERROR: run this script inside Ubuntu (recommended: Ubuntu 22.04 on WSL2)." >&2
  exit 1
fi
if [[ "$(dpkg --print-architecture)" != amd64 ]]; then
  echo "ERROR: this script currently builds amd64 Debian packages; host architecture is $(dpkg --print-architecture)." >&2
  exit 1
fi

# Resolve release version, machine-local cache paths, and staging/publish helpers.
. ./build-common.bash

# Use a local cache outside the shared/synced checkout.
LOCAL_BUILD_ROOT="${GEPHGUI_PKG_BUILD_ROOT:-${XDG_CACHE_HOME:-$HOME/.cache}/geph-slint-pkg}"
mkdir -p "$LOCAL_BUILD_ROOT"
export GEPHGUI_PKG_BUILD_ROOT="$LOCAL_BUILD_ROOT"
export CARGO_HOME="${CARGO_HOME:-$HOME/.cargo}"
export RUSTUP_HOME="${RUSTUP_HOME:-$HOME/.rustup}"
export CARGO_TARGET_DIR="${CARGO_TARGET_DIR:-$LOCAL_BUILD_ROOT/target}"
export PATH="$CARGO_HOME/bin:$PATH"

# Keep host changes explicit: report missing development packages and let the
# user install them, rather than invoking apt or sudo from the build script.
packages=(
  build-essential ca-certificates curl git pkg-config rsync libgtk-3-dev libssl-dev
  libfontconfig1-dev libfreetype6-dev libglib2.0-dev
  libx11-dev libx11-xcb-dev libxcb1-dev libxcb-render0-dev
  libxcb-shape0-dev libxcb-xfixes0-dev libxcb-xkb-dev
  libxkbcommon-dev libxkbcommon-x11-dev libxrandr-dev
  libxcursor-dev libxi-dev libwayland-dev libegl1-mesa-dev
  libgles2-mesa-dev libvulkan-dev libxdo-dev
)
missing=()
for package in "${packages[@]}"; do
  if ! dpkg-query -W -f='${db:Status-Status}' "$package" 2>/dev/null | grep -qx installed; then
    missing+=("$package")
  fi
done
if ((${#missing[@]})); then
  echo "ERROR: missing build dependencies: ${missing[*]}" >&2
  echo "Install with: sudo apt update && sudo apt install ${packages[*]}" >&2
  exit 1
fi
if ! command -v cargo >/dev/null 2>&1; then
  echo "ERROR: Cargo is not installed for this user. Install Rust with rustup, then retry." >&2
  exit 1
fi
if ! rustup show active-toolchain >/dev/null 2>&1; then
  echo "ERROR: no Rust toolchain is configured in RUSTUP_HOME=$RUSTUP_HOME." >&2
  echo "Install and select one with: rustup toolchain install stable && rustup default stable" >&2
  exit 1
fi

exec bash ./debian/build-deb-inner.sh

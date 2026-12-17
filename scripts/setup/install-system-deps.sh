#!/usr/bin/env bash
# Install the system packages needed to build Veesta Desk (client + server)
# on Ubuntu 24.04 / Debian 12+. Package list derived from the upstream
# `build-rustdesk-linux` job in .github/workflows/flutter-build.yml, plus the
# tools used by the Veesta Desk test and packaging scripts.
set -euo pipefail
SUDO=""; [ "$(id -u)" -eq 0 ] || SUDO="sudo"
export DEBIAN_FRONTEND=noninteractive

$SUDO apt-get update -y
$SUDO apt-get install -y --no-install-recommends \
  build-essential clang cmake curl gcc g++ git \
  libayatana-appindicator3-dev libasound2-dev libclang-dev \
  libgstreamer1.0-dev libgstreamer-plugins-base1.0-dev \
  libgtk-3-dev libpam0g-dev libpulse-dev libva-dev libunwind-dev \
  libxcb-randr0-dev libxcb-shape0-dev libxcb-xfixes0-dev \
  libxdo-dev libxfixes-dev libssl-dev llvm-dev \
  nasm yasm ninja-build pkg-config python3 python3-pip python3-venv \
  rpm unzip zip wget xz-utils tree file \
  autoconf automake libtool bison flex \
  meson libdrm-dev libegl1-mesa-dev libgles2-mesa-dev libcap-dev libseccomp-dev
# Runtime / test tooling: virtual display, software GL, screenshots, input.
$SUDO apt-get install -y --no-install-recommends \
  xvfb xauth x11-utils x11-xserver-utils xdotool imagemagick \
  libgl1-mesa-dri libglx-mesa0 libegl1 mesa-utils \
  dbus-x11 at-spi2-core fonts-dejavu-core fonts-noto-core \
  libxdo3 libpulse0 libappindicator3-1 gstreamer1.0-plugins-base \
  gstreamer1.0-pipewire librsvg2-bin icnsutils icoutils binutils sqlite3 \
  netcat-openbsd iproute2 procps cpio musl-tools
echo "system dependencies installed"

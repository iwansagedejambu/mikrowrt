#!/bin/sh
set -eu

# Setup VPS Linux x86_64 (Debian/Ubuntu) untuk build MikroWrt Tahap 1
# Opsional:
#   OPENWRT_VER=24.10.1 sh scripts/setup-vps.sh

ARCH="$(uname -m)"
if [ "$ARCH" != "x86_64" ]; then
	echo "[FAIL] OpenWrt Image Builder prebuilt membutuhkan host x86_64 (terdeteksi: $ARCH)"
	exit 1
fi

SUDO=""
if [ "$(id -u)" -ne 0 ]; then
	if command -v sudo >/dev/null 2>&1; then
		SUDO="sudo"
	else
		echo "[FAIL] Jalankan sebagai root atau pasang sudo terlebih dahulu."
		exit 1
	fi
fi

echo "[1/4] Memasang dependensi sistem (apt)..."
$SUDO apt-get update
$SUDO apt-get install -y \
	build-essential ca-certificates curl file gawk gettext git \
	libncurses-dev python3 python3-setuptools rsync unzip wget zstd

echo "[2/4] Memasang cross-compiler mipsel-linux-musl (musl.cc)..."
TC_DIR="$HOME/toolchains"
mkdir -p "$TC_DIR"
if [ ! -x "$TC_DIR/mipsel-linux-musl-cross/bin/mipsel-linux-musl-gcc" ]; then
	wget -O "$TC_DIR/mipsel-linux-musl-cross.tgz" "https://musl.cc/mipsel-linux-musl-cross.tgz"
	tar -xzf "$TC_DIR/mipsel-linux-musl-cross.tgz" -C "$TC_DIR"
	rm -f "$TC_DIR/mipsel-linux-musl-cross.tgz"
fi
export PATH="$TC_DIR/mipsel-linux-musl-cross/bin:$PATH"
mipsel-linux-musl-gcc --version | head -n 1

echo "[3/4] Memasang Rust nightly + rust-src (untuk target Tier-3 mipsel-unknown-linux-musl)..."
if ! command -v rustup >/dev/null 2>&1; then
	curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --default-toolchain nightly
fi
# shellcheck source=/dev/null
[ -f "$HOME/.cargo/env" ] && . "$HOME/.cargo/env"
rustup toolchain install nightly --component rust-src

echo "[4/4] Mengunduh OpenWrt 24.10.x Image Builder (ramips/mt76x8)..."
if [ -z "${OPENWRT_VER:-}" ]; then
	# Deteksi rilis minor 24.10.x terbaru secara otomatis, fallback ke 24.10.0
	OPENWRT_VER="$(curl -fsSL https://downloads.openwrt.org/releases/ \
		| grep -oE '24\.10\.[0-9]+' \
		| sort -V \
		| tail -n 1 || true)"
	OPENWRT_VER="${OPENWRT_VER:-24.10.0}"
fi
echo "      Versi OpenWrt terpilih: $OPENWRT_VER"

IB_PARENT="$HOME/openwrt-ib"
IB_NAME="openwrt-imagebuilder-${OPENWRT_VER}-ramips-mt76x8.Linux-x86_64"
IB_DIR="$IB_PARENT/$IB_NAME"
mkdir -p "$IB_PARENT"

if [ ! -d "$IB_DIR" ]; then
	URL="https://downloads.openwrt.org/releases/${OPENWRT_VER}/targets/ramips/mt76x8/${IB_NAME}.tar.zst"
	echo "      Mengunduh: $URL"
	wget -O "$IB_PARENT/${IB_NAME}.tar.zst" "$URL"
	tar --zstd -xf "$IB_PARENT/${IB_NAME}.tar.zst" -C "$IB_PARENT"
	rm -f "$IB_PARENT/${IB_NAME}.tar.zst"
fi

# Simpan env helper agar mudah di-source sebelum build
cat > "$HOME/.mikrowrt-env" <<EOF
export PATH="$TC_DIR/mipsel-linux-musl-cross/bin:\$HOME/.cargo/bin:\$PATH"
export IMAGEBUILDER="$IB_DIR"
export MIPSEL_LINKER="mipsel-linux-musl-gcc"
EOF

echo ""
echo "=========================================================="
echo "Setup VPS selesai!"
echo "Jalankan perintah berikut untuk memulai build Tahap 1:"
echo "  . ~/.mikrowrt-env"
echo "  sh ~/mikrowrt/scripts/build.sh"
echo "=========================================================="

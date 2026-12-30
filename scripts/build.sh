#!/bin/sh
set -eu

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
IB="${IMAGEBUILDER:?set IMAGEBUILDER ke folder openwrt-imagebuilder-24.10.x-ramips-mt76x8}"
TARGET="mipsel-unknown-linux-musl"
BIN="$ROOT/daemon-rust/target/$TARGET/release/mikrowrt-daemon"
CLAWDGET_BIN="$ROOT/openwrt/files/usr/bin/clawdget"
MAX_BIN=716800

# Profil perangkat OpenWrt ramips/mt76x8 yang didukung:
#   - xiaomi_mi-router-4c : Xiaomi Mi Router 4C (R4CM)
#   - xiaomi_miwifi-3c    : Xiaomi Mi Router 3C (R3L)
# Bisa override satu profil lewat PROFILE=xiaomi_miwifi-3c atau beberapa lewat PROFILES="..."
if [ -n "${PROFILE:-}" ] && [ -z "${PROFILES:-}" ]; then
	PROFILES="$PROFILE"
fi
PROFILES="${PROFILES:-xiaomi_mi-router-4c xiaomi_miwifi-3c}"

# Paket Tahap 1 + AI TLS + LuCI Light on-demand + DoH: tanpa IPv6/USB/luci-ssl/adblock lokal
# Tambahkan "-ppp -ppp-mod-pppoe" ke PACKAGES jika WAN 100% DHCP (bukan PPPoE).
PACKAGES="${PACKAGES:--odhcp6c -odhcpd-ipv6only ca-bundle luci-light luci-app-sqm luci-app-mwan3 luci-app-https-dns-proxy https-dns-proxy sqm-scripts kmod-sched-cake mwan3 iptables-nft}"

cd "$ROOT/daemon-rust"

# Karena mipsel-unknown-linux-musl adalah target Tier 3 di Rust modern:
# 1) Jika 'cross' tersedia -> pakai cross + build-std otomatis
# 2) Jika tidak -> pakai cargo +nightly -Z build-std=std,panic_abort
if command -v cross >/dev/null 2>&1; then
	echo "[build] Menggunakan cross untuk target $TARGET"
	RUSTFLAGS="-C target-cpu=mips32r2 -C target-feature=+crt-static" \
		cross +nightly build --release --target "$TARGET" -Z build-std=std,panic_abort
else
	# Auto-detect linker cross-compile (OpenWrt SDK soft-float vs musl.cc)
	if [ -n "${MIPSEL_LINKER:-}" ]; then
		LINKER="$MIPSEL_LINKER"
	elif command -v mipsel-openwrt-linux-musl-gcc >/dev/null 2>&1; then
		LINKER="mipsel-openwrt-linux-musl-gcc"
	elif command -v mipsel-linux-musl-gcc >/dev/null 2>&1; then
		LINKER="mipsel-linux-musl-gcc"
	else
		echo "[FAIL] Linker mipsel tidak ditemukan di PATH (cari: mipsel-openwrt-linux-musl-gcc atau mipsel-linux-musl-gcc)."
		echo "       Set MIPSEL_LINKER=/path/ke/gcc atau pasang OpenWrt SDK / toolchain musl terlebih dahulu."
		exit 1
	fi

	echo "[build] Menggunakan cargo +nightly (-Z build-std) + linker=$LINKER untuk target $TARGET"
	CARGO_TARGET_MIPSEL_UNKNOWN_LINUX_MUSL_LINKER="$LINKER" \
	RUSTFLAGS="-C target-cpu=mips32r2 -C target-feature=+crt-static -C link-self-contained=no" \
		cargo +nightly build --release --target "$TARGET" -Z build-std=std,panic_abort
fi

verify_mips_softfloat() {
	TARGET_BIN="$1"
	LABEL="$2"
	file "$TARGET_BIN" | grep -qi 'mips' || { echo "[FAIL] $LABEL bukan arsitektur mipsel"; exit 1; }
	file "$TARGET_BIN" | grep -qi 'statically linked' || { echo "[FAIL] $LABEL bukan statically linked"; exit 1; }
	if command -v readelf >/dev/null 2>&1; then
		readelf -A "$TARGET_BIN" | grep -qi 'Soft float' || { echo "[FAIL] $LABEL bukan Soft float!"; exit 1; }
		readelf -A "$TARGET_BIN" | grep -qi 'MIPS32r2' || { echo "[FAIL] $LABEL bukan MIPS32r2!"; exit 1; }
	fi
}

SIZE="$(stat -c%s "$BIN")"
echo "[check] Ukuran mikrowrt-daemon: $SIZE byte (batas: $MAX_BIN byte)"
[ "$SIZE" -le "$MAX_BIN" ] || { echo "[FAIL] mikrowrt-daemon melebihi 700 KB"; exit 1; }
verify_mips_softfloat "$BIN" "mikrowrt-daemon"

if [ -f "$CLAWDGET_BIN" ]; then
	CSIZE="$(stat -c%s "$CLAWDGET_BIN")"
	echo "[check] Ukuran clawdget: $CSIZE byte"
	verify_mips_softfloat "$CLAWDGET_BIN" "clawdget"
elif [ "${REQUIRE_CLAWDGET:-0}" = "1" ]; then
	echo "[FAIL] clawdget binary wajib ada di $CLAWDGET_BIN (REQUIRE_CLAWDGET=1)"
	exit 1
else
	echo "[WARN] $CLAWDGET_BIN belum ada; jalankan scripts/build-clawdget.sh untuk menyertakan fitur AI."
fi

mkdir -p "$ROOT/openwrt/files/usr/sbin"
cp "$BIN" "$ROOT/openwrt/files/usr/sbin/mikrowrt-daemon"

# Set izin file overlay yang aman & executable
chmod 600 "$ROOT/openwrt/files/etc/config/mikrowrt"
chmod 644 "$ROOT/openwrt/files/etc/mikrowrt/ai-system-prompt.txt"
chmod 755 "$ROOT/openwrt/files/usr/sbin/mikrowrt-daemon" \
          "$ROOT/openwrt/files/etc/init.d/mikrowrt" \
          "$ROOT/openwrt/files/etc/uci-defaults/99-mikrowrt" \
          "$ROOT/openwrt/files/usr/bin/mikrowrt-ai" \
          "$ROOT/openwrt/files/usr/bin/mikrowrt-confirm" \
          "$ROOT/openwrt/files/usr/bin/mikrowrt-setup" \
          "$ROOT/openwrt/files/usr/bin/mikrowrt-ui" \
          "$ROOT/openwrt/files/usr/libexec/mikrowrt/safe-apply" \
          "$ROOT/openwrt/files/usr/libexec/mikrowrt/set-sqm" \
          "$ROOT/openwrt/files/usr/libexec/mikrowrt/set-wifi" \
          "$ROOT/openwrt/files/usr/libexec/mikrowrt/set-dns" \
          "$ROOT/openwrt/files/usr/libexec/mikrowrt/diag-net"
[ -f "$CLAWDGET_BIN" ] && chmod 755 "$CLAWDGET_BIN"

cd "$IB"
for P in $PROFILES; do
	echo ""
	echo "=========================================================="
	echo "[imagebuilder] Memverifikasi manifest paket untuk profil: $P"
	echo "=========================================================="
	make manifest PROFILE="$P" PACKAGES="$PACKAGES"

	echo "[imagebuilder] Membangun image firmware untuk profil: $P"
	make image PROFILE="$P" \
		PACKAGES="$PACKAGES" \
		FILES="$ROOT/openwrt/files"

	ls -lh bin/targets/ramips/mt76x8/*"${P}"*sysupgrade*.bin
done

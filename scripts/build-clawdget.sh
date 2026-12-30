#!/bin/sh
set -eu

# build-clawdget.sh: Build static slim clawdget (MIPS32r2 soft-float, musl)
# menggunakan OpenWrt 24.10 SDK (mipsel-openwrt-linux-musl-gcc).
#
# Env:
#   CROSS         prefix toolchain (default: mipsel-openwrt-linux-musl-)
#   CLAWDGET_REF  commit/tag repo apsara2825/clawdget
#   OUT_BIN       jalur file binary output (default: openwrt/files/usr/bin/clawdget)
#   WORK_DIR      direktori kerja build sementara (default: /tmp/clawdget-build)

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CROSS="${CROSS:-mipsel-openwrt-linux-musl-}"
CLAWDGET_REPO="${CLAWDGET_REPO:-https://github.com/apsara2825/clawdget.git}"
CLAWDGET_REF="${CLAWDGET_REF:-e2be7629362e6321a32f4fda49f1b9947e2775cb}"
MBEDTLS_VER="${MBEDTLS_VER:-2.28.8}"
CURL_VER="${CURL_VER:-7.88.1}"
OUT_BIN="${OUT_BIN:-$ROOT/openwrt/files/usr/bin/clawdget}"
WORK_DIR="${WORK_DIR:-/tmp/clawdget-build}"
JOBS="${JOBS:-$(nproc 2>/dev/null || echo 4)}"

CC="${CROSS}gcc"
AR="${CROSS}ar"
STRIP="${CROSS}strip"
TRIPLE="$(basename "${CROSS%-}")"
MIPS_CFLAGS="-Os -mips32r2 -msoft-float -ffunction-sections -fdata-sections"

command -v "$CC" >/dev/null 2>&1 || {
	echo "[FAIL] Compiler $CC tidak ditemukan di PATH." >&2
	exit 1
}

mkdir -p "$WORK_DIR/deps" "$(dirname "$OUT_BIN")"
SRC_DIR="$WORK_DIR/clawdget"
DEPS="$WORK_DIR/deps"
STAGE="$WORK_DIR/stage-$TRIPLE"

echo "[clawdget] 1/4 Mengunduh source clawdget ($CLAWDGET_REF)..."
if [ ! -d "$SRC_DIR/.git" ]; then
	git clone --depth 1 "$CLAWDGET_REPO" "$SRC_DIR"
fi
git -C "$SRC_DIR" fetch --depth 1 origin "$CLAWDGET_REF"
git -C "$SRC_DIR" checkout --force "$CLAWDGET_REF"

echo "[clawdget] 2/4 Mengunduh & membangun mbedtls $MBEDTLS_VER (static soft-float)..."
if [ ! -d "$DEPS/mbedtls-$MBEDTLS_VER" ]; then
	curl -fSL --retry 3 --retry-delay 5 \
		-o "$DEPS/mbedtls-$MBEDTLS_VER.tar.gz" \
		"https://github.com/Mbed-TLS/mbedtls/archive/refs/tags/v$MBEDTLS_VER.tar.gz"
	tar -xzf "$DEPS/mbedtls-$MBEDTLS_VER.tar.gz" -C "$DEPS"
fi

rm -rf "$STAGE"
mkdir -p "$STAGE/include" "$STAGE/lib"
make -C "$DEPS/mbedtls-$MBEDTLS_VER" clean >/dev/null 2>&1 || true
make -C "$DEPS/mbedtls-$MBEDTLS_VER" -j"$JOBS" SHARED=1 \
	CC="$CC" AR="$AR" CFLAGS="-std=gnu99 $MIPS_CFLAGS" lib >/dev/null
cp -r "$DEPS/mbedtls-$MBEDTLS_VER/include/." "$STAGE/include/"
cp "$DEPS/mbedtls-$MBEDTLS_VER/library/"*.a "$STAGE/lib/"
cp "$DEPS/mbedtls-$MBEDTLS_VER/library/"libmbed*.so* "$STAGE/lib/" 2>/dev/null || true

echo "[clawdget] 3/4 Mengunduh & membangun libcurl $CURL_VER (static HTTP/HTTPS-only mbedtls)..."
if [ ! -d "$DEPS/curl-$CURL_VER" ]; then
	curl -fSL --retry 3 --retry-delay 5 \
		-o "$DEPS/curl-$CURL_VER.tar.gz" \
		"https://curl.se/download/curl-$CURL_VER.tar.gz"
	tar -xzf "$DEPS/curl-$CURL_VER.tar.gz" -C "$DEPS"
fi

(
	cd "$DEPS/curl-$CURL_VER"
	make distclean >/dev/null 2>&1 || true
	./configure \
		--build="$(cc -dumpmachine 2>/dev/null || echo x86_64-pc-linux-gnu)" \
		--host="$TRIPLE" \
		--with-mbedtls="$STAGE" \
		--without-openssl --without-zlib --without-brotli --without-zstd \
		--without-libpsl --without-libidn2 --without-nghttp2 \
		--without-librtmp --without-libssh2 \
		--disable-ftp --disable-file --disable-dict --disable-telnet \
		--disable-tftp --disable-rtsp --disable-pop3 --disable-imap \
		--disable-smb --disable-smtp --disable-gopher --disable-mqtt \
		--disable-ntlm --disable-ldap --disable-ldaps --disable-manual \
		--disable-threaded-resolver --disable-cookies --disable-alt-svc \
		--disable-hsts --disable-doh --disable-netrc --disable-verbose \
		--disable-shared --enable-static \
		CC="$CC" CFLAGS="$MIPS_CFLAGS" LDFLAGS="-Wl,-rpath-link=$STAGE/lib" \
		> "$WORK_DIR/curl-conf.log" 2>&1
	make -C lib -j"$JOBS" > "$WORK_DIR/curl-build.log" 2>&1
)

[ -f "$DEPS/curl-$CURL_VER/lib/.libs/libcurl.a" ] || {
	echo "[FAIL] Build libcurl.a gagal. Tail log:" >&2
	tail -n 40 "$WORK_DIR/curl-conf.log" "$WORK_DIR/curl-build.log" >&2 || true
	exit 1
}

echo "[clawdget] 4/4 Mengompilasi & menautkan clawdget slim (static MIPS32r2 soft-float)..."
SRCS=""
for f in "$SRC_DIR"/src/*.c; do
	case "$(basename "$f")" in
		gateway.c) continue ;;
		*) SRCS="$SRCS $f" ;;
	esac
done
SRCS="$SRCS $SRC_DIR/thirdparty/cjson.c"

# shellcheck disable=SC2086
"$CC" -std=gnu99 -Wall $MIPS_CFLAGS \
	-I"$SRC_DIR/src" -I"$SRC_DIR/thirdparty" \
	-I"$DEPS/curl-$CURL_VER/include" -I"$STAGE/include" \
	$SRCS \
	"$DEPS/curl-$CURL_VER/lib/.libs/libcurl.a" \
	"$STAGE/lib/libmbedtls.a" "$STAGE/lib/libmbedx509.a" "$STAGE/lib/libmbedcrypto.a" \
	-static -Wl,--gc-sections -lpthread -ldl -lgcc_eh \
	-o "$OUT_BIN"

"$STRIP" "$OUT_BIN"
chmod 755 "$OUT_BIN"

echo "[clawdget] Verifikasi binary ELF..."
SIZE="$(stat -c%s "$OUT_BIN")"
echo "  Ukuran : $SIZE bytes"
echo "  File   : $(file "$OUT_BIN")"
file "$OUT_BIN" | grep -qi 'mips' || { echo "[FAIL] clawdget bukan binary MIPS" >&2; exit 1; }
file "$OUT_BIN" | grep -qi 'statically linked' || { echo "[FAIL] clawdget bukan statically linked" >&2; exit 1; }
readelf -A "$OUT_BIN" | grep -qi 'Soft float' || { echo "[FAIL] clawdget bukan Soft float!" >&2; exit 1; }
readelf -A "$OUT_BIN" | grep -qi 'MIPS32r2' || { echo "[FAIL] clawdget bukan MIPS32r2!" >&2; exit 1; }
echo "[clawdget] OK — 100% MIPS32r2 Soft float static binary siap di $OUT_BIN"

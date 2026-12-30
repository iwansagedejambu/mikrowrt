#!/bin/sh
set -eu

# flash.sh: Skrip flasher otomatis & aman untuk MikroWrt (Xiaomi Mi Router 4C & 3C)
# Target: Router yang sudah menjalankan OpenWrt dan dapat diakses via SSH.
#
# Fitur keamanan wajib:
#   1. Auto-detect model router via /tmp/sysinfo/board_name (tolak jika tidak cocok)
#   2. Auto-backup partisi kritis MTD (u-boot/Bootloader & factory/eeprom) ke backup/
#   3. Verifikasi SHA-256 ganda (lokal vs SHA256SUMS.txt, lalu ulang di router /tmp/fw.bin)
#   4. Konfirmasi eksplisit (ketik YES) sebelum menjalankan sysupgrade -n

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

TARGET="root@192.168.1.1"
FW_DIR="$ROOT_DIR/dist"
USE_LATEST=0
REPO="iwansagedejambu/mikrowrt"
SKIP_BACKUP=0
TMP_DL_DIR=""

usage() {
	cat <<EOF
Penggunaan: $0 [opsi] [user@host]

Opsi:
  --host <user@ip>   Target SSH router (default: root@192.168.1.1)
  --dir <path>       Folder lokal berisi *.bin & SHA256SUMS.txt (default: ./dist)
  --latest           Unduh otomatis .bin & SHA256SUMS.txt dari GitHub Releases terbaru
  --repo <owner/rep> Repo GitHub untuk --latest (default: iwansagedejambu/mikrowrt)
  --skip-backup      Lewati auto-backup partisi MTD (TIDAK DISARANKAN)
  -h, --help         Tampilkan bantuan ini

Contoh:
  $0
  $0 --latest root@192.168.1.1
  $0 --dir ./dist --host root@192.168.1.1
EOF
	exit 0
}

cleanup() {
	if [ -n "$TMP_DL_DIR" ] && [ -d "$TMP_DL_DIR" ]; then
		rm -rf "$TMP_DL_DIR"
	fi
}
trap cleanup EXIT

while [ "$#" -gt 0 ]; do
	case "$1" in
		--host)
			[ "$#" -ge 2 ] || { echo "[ERROR] --host memerlukan argumen." >&2; exit 1; }
			TARGET="$2"; shift 2 ;;
		--dir)
			[ "$#" -ge 2 ] || { echo "[ERROR] --dir memerlukan argumen." >&2; exit 1; }
			FW_DIR="$2"; shift 2 ;;
		--latest)
			USE_LATEST=1; shift ;;
		--repo)
			[ "$#" -ge 2 ] || { echo "[ERROR] --repo memerlukan argumen." >&2; exit 1; }
			REPO="$2"; shift 2 ;;
		--skip-backup)
			SKIP_BACKUP=1; shift ;;
		-h|--help)
			usage ;;
		-*)
			echo "[ERROR] Opsi tidak dikenal: $1" >&2; exit 1 ;;
		*)
			TARGET="$1"; shift ;;
	esac
done

calc_sha256() {
	if command -v sha256sum >/dev/null 2>&1; then
		sha256sum "$1" | awk '{print tolower($1)}'
	elif command -v shasum >/dev/null 2>&1; then
		shasum -a 256 "$1" | awk '{print tolower($1)}'
	else
		echo "[ERROR] sha256sum / shasum tidak ditemukan di PC ini." >&2
		exit 1
	fi
}

SSH_OPTS="-o ConnectTimeout=8 -o StrictHostKeyChecking=accept-new"

echo "[1/4] Mendeteksi model router via SSH ($TARGET)..."
# shellcheck disable=SC2086
BOARD_NAME="$(ssh $SSH_OPTS "$TARGET" "cat /tmp/sysinfo/board_name 2>/dev/null" | tr -d '\r\n' || true)"
if [ -z "$BOARD_NAME" ]; then
	echo "[ERROR] Gagal membaca /tmp/sysinfo/board_name dari $TARGET." >&2
	echo "        Pastikan router sudah menjalankan OpenWrt dan SSH dapat diakses." >&2
	exit 1
fi

case "$BOARD_NAME" in
	xiaomi,mi-router-4c)
		PROFILE="xiaomi_mi-router-4c"
		MODEL_LABEL="Xiaomi Mi Router 4C (R4CM)"
		;;
	xiaomi,miwifi-3c)
		PROFILE="xiaomi_miwifi-3c"
		MODEL_LABEL="Xiaomi Mi Router 3C (R3L)"
		;;
	*)
		echo "[ERROR] Model router tidak didukung: '$BOARD_NAME'" >&2
		echo "        Didukung hanya: xiaomi,mi-router-4c dan xiaomi,miwifi-3c" >&2
		exit 1
		;;
esac
echo "      Terdeteksi: $MODEL_LABEL (board_name=$BOARD_NAME -> profil=$PROFILE)"

# Siapkan firmware (lokal atau unduh dari GitHub Releases terbaru)
if [ "$USE_LATEST" -eq 1 ]; then
	TMP_DL_DIR="$(mktemp -d)"
	FW_DIR="$TMP_DL_DIR"
	echo "[dl]  Mengunduh release terbaru untuk profil $PROFILE dari $REPO..."
	if command -v gh >/dev/null 2>&1; then
		gh release download --repo "$REPO" \
			--pattern "*${PROFILE}*sysupgrade*.bin" \
			--pattern "SHA256SUMS.txt" \
			--dir "$FW_DIR"
	elif command -v curl >/dev/null 2>&1; then
		API_URL="https://api.github.com/repos/${REPO}/releases/latest"
		AUTH_HDR=""
		[ -n "${GITHUB_TOKEN:-}" ] && AUTH_HDR="Authorization: Bearer $GITHUB_TOKEN"
		if [ -n "$AUTH_HDR" ]; then
			REL_JSON="$(curl -fsSL -H "$AUTH_HDR" "$API_URL")"
		else
			REL_JSON="$(curl -fsSL "$API_URL")"
		fi
		BIN_URL="$(printf '%s\n' "$REL_JSON" | grep -oE 'https://[^"]+'"${PROFILE}"'[^"]*sysupgrade[^"]*\.bin' | head -n 1 || true)"
		SUM_URL="$(printf '%s\n' "$REL_JSON" | grep -oE 'https://[^"]+/SHA256SUMS\.txt' | head -n 1 || true)"
		if [ -z "$BIN_URL" ] || [ -z "$SUM_URL" ]; then
			echo "[ERROR] Asset release untuk $PROFILE atau SHA256SUMS.txt tidak ditemukan di $REPO." >&2
			echo "        (Jika repo private, pasang & login 'gh' CLI atau set GITHUB_TOKEN.)" >&2
			exit 1
		fi
		BIN_NAME="$(basename "$BIN_URL")"
		curl -fSL -o "$FW_DIR/$BIN_NAME" "$BIN_URL"
		curl -fSL -o "$FW_DIR/SHA256SUMS.txt" "$SUM_URL"
	else
		echo "[ERROR] --latest memerlukan 'gh' CLI atau 'curl'." >&2
		exit 1
	fi
fi

FW_BIN=""
for f in "$FW_DIR"/*"${PROFILE}"*sysupgrade*.bin; do
	if [ -f "$f" ]; then
		FW_BIN="$f"
		break
	fi
done

if [ -z "$FW_BIN" ] || [ ! -f "$FW_BIN" ]; then
	echo "[ERROR] File firmware untuk profil '$PROFILE' tidak ditemukan di: $FW_DIR" >&2
	exit 1
fi

SUM_FILE="$FW_DIR/SHA256SUMS.txt"
if [ ! -f "$SUM_FILE" ]; then
	echo "[ERROR] File SHA256SUMS.txt tidak ditemukan di: $FW_DIR" >&2
	exit 1
fi

FW_BASENAME="$(basename "$FW_BIN")"
FW_SIZE="$(wc -c < "$FW_BIN" | tr -d ' ')"

# 2. Auto-backup partisi kritis MTD sebelum flashing
BACKUP_DIR="SKIPPED (--skip-backup)"
if [ "$SKIP_BACKUP" -eq 0 ]; then
	TS="$(date +%Y%m%d-%H%M%S)"
	BACKUP_DIR="$ROOT_DIR/backup/${PROFILE}-${TS}"
	mkdir -p "$BACKUP_DIR"
	echo "[2/4] Membaca /proc/mtd & mem-backup partisi kritis ke: $BACKUP_DIR"

	# shellcheck disable=SC2086
	MTD_TABLE="$(ssh $SSH_OPTS "$TARGET" "cat /proc/mtd")"
	printf '%s\n' "$MTD_TABLE" > "$BACKUP_DIR/proc_mtd.txt"

	GOT_BOOT=0
	GOT_FACTORY=0

	# Parse baris mtdX: size erasesize "label"
	while IFS= read -r line; do
		case "$line" in
			mtd[0-9]*:*)
				DEV="$(printf '%s\n' "$line" | cut -d: -f1)"
				HEX_SZ="$(printf '%s\n' "$line" | awk '{print $2}')"
				EXP_SZ=$(( 0x$HEX_SZ ))
				LABEL="$(printf '%s\n' "$line" | sed -n 's/.*" *\([^"]*\) *".*/\1/p')"
				LABEL_LC="$(printf '%s' "$LABEL" | tr 'A-Z' 'a-z')"
				WANT=0
				case "$LABEL_LC" in
					u-boot|bootloader) WANT=1; GOT_BOOT=1 ;;
					factory|eeprom)    WANT=1; GOT_FACTORY=1 ;;
					u-boot-env|config|bdata) WANT=1 ;;
				esac
				if [ "$WANT" -eq 1 ]; then
					SAFE_LBL="$(printf '%s' "$LABEL_LC" | tr -c 'a-z0-9_-' '_')"
					OUT_F="$BACKUP_DIR/${DEV}_${SAFE_LBL}.bin"
					echo "      -> Backup /dev/${DEV} (${LABEL}, expected ${EXP_SZ} byte)..."
					# Gunakan ssh -n agar stdin loop ($MTD_TABLE) tidak tersedot oleh ssh
					# shellcheck disable=SC2086
					ssh -n $SSH_OPTS "$TARGET" "dd if=/dev/${DEV} bs=65536 2>/dev/null" > "$OUT_F"
					SZ="$(wc -c < "$OUT_F" | tr -d ' ')"
					if [ "$SZ" -ne "$EXP_SZ" ]; then
						echo "[ERROR] Backup /dev/${DEV} (${LABEL}) terpotong/tidak valid! Aktual=${SZ} byte, Seharusnya=${EXP_SZ} byte (0x${HEX_SZ}). Proses dibatalkan." >&2
						exit 1
					fi
					echo "         OK ($SZ / $EXP_SZ byte)"
				fi
				;;
		esac
	done <<EOF
$MTD_TABLE
EOF

	if [ "$GOT_BOOT" -ne 1 ] || [ "$GOT_FACTORY" -ne 1 ]; then
		echo "[ERROR] Partisi kritis tidak lengkap di /proc/mtd (bootloader=$GOT_BOOT, factory/eeprom=$GOT_FACTORY)." >&2
		echo "        Lihat $BACKUP_DIR/proc_mtd.txt. Proses dibatalkan demi keamanan." >&2
		exit 1
	fi
else
	echo "[2/4] [WARN] Auto-backup dilewati atas permintaan --skip-backup!"
fi

# 3. Verifikasi SHA-256 ganda (lokal & remote /tmp/fw.bin)
echo "[3/4] Memverifikasi SHA-256 lokal & mengunggah firmware ke /tmp/fw.bin..."
EXPECTED_HASH="$(awk -v f="$FW_BASENAME" '$2 == f || $2 == ("*" f) {print tolower($1); exit}' "$SUM_FILE")"
if [ -z "$EXPECTED_HASH" ]; then
	echo "[ERROR] Entri SHA-256 untuk '$FW_BASENAME' tidak ditemukan di $SUM_FILE" >&2
	exit 1
fi

LOCAL_HASH="$(calc_sha256 "$FW_BIN")"
if [ "$LOCAL_HASH" != "$EXPECTED_HASH" ]; then
	echo "[ERROR] SHA-256 lokal TIDAK COCOK!" >&2
	echo "        Expected: $EXPECTED_HASH" >&2
	echo "        Actual  : $LOCAL_HASH" >&2
	exit 1
fi
echo "      SHA-256 lokal cocok: $LOCAL_HASH"

# Gunakan scp -O (legacy SCP) karena OpenWrt minimalis tidak memasang sftp-server
# shellcheck disable=SC2086
if ! scp -O $SSH_OPTS "$FW_BIN" "${TARGET}:/tmp/fw.bin" 2>/dev/null; then
	# shellcheck disable=SC2086
	scp $SSH_OPTS "$FW_BIN" "${TARGET}:/tmp/fw.bin"
fi

# shellcheck disable=SC2086
REMOTE_HASH="$(ssh $SSH_OPTS "$TARGET" "sha256sum /tmp/fw.bin | awk '{print tolower(\$1)}'" | tr -d '\r\n')"
if [ "$REMOTE_HASH" != "$EXPECTED_HASH" ]; then
	echo "[ERROR] SHA-256 di router (/tmp/fw.bin) TIDAK COCOK! Menghapus /tmp/fw.bin..." >&2
	echo "        Expected: $EXPECTED_HASH" >&2
	echo "        Remote  : $REMOTE_HASH" >&2
	# shellcheck disable=SC2086
	ssh $SSH_OPTS "$TARGET" "rm -f /tmp/fw.bin" >/dev/null 2>&1 || true
	exit 1
fi
echo "      SHA-256 router cocok: $REMOTE_HASH"

# 4. Ringkasan & konfirmasi eksplisit
echo ""
echo "================================================================"
echo " RINGKASAN PRA-FLASH MIKROWRT"
echo "================================================================"
echo " Target SSH   : $TARGET"
echo " Model Router : $MODEL_LABEL ($BOARD_NAME)"
echo " File Firmware: $FW_BASENAME ($FW_SIZE byte)"
echo " Folder Backup: $BACKUP_DIR"
echo " SHA-256      : $REMOTE_HASH (COCOK 100%)"
echo " Perintah     : sysupgrade -n /tmp/fw.bin (reset konfigurasi lama)"
echo "================================================================"
printf "Ketik YES (huruf besar) untuk mulai flashing: "
read -r CONFIRM

if [ "$CONFIRM" != "YES" ]; then
	echo "[BATAL] Konfirmasi bukan 'YES'. Membersihkan /tmp/fw.bin di router..."
	# shellcheck disable=SC2086
	ssh $SSH_OPTS "$TARGET" "rm -f /tmp/fw.bin" >/dev/null 2>&1 || true
	exit 1
fi

echo "[4/4] Menjalankan sysupgrade -n /tmp/fw.bin (JANGAN CABUT DAYA ROUTER)..."
# shellcheck disable=SC2086
ssh $SSH_OPTS "$TARGET" "sysupgrade -n /tmp/fw.bin" || true

echo ""
echo "================================================================"
echo " Perintah sysupgrade telah dikirim ke router."
echo " Tunggu 1-2 menit hingga LED biru menyala solid, lalu jalankan:"
echo "   ssh $TARGET"
echo "   mikrowrt-setup"
echo "================================================================"

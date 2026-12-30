# MikroWrt — Custom OpenWrt 24.10 + Rust Daemon untuk Xiaomi Mi Router 4C & 3C

**MikroWrt** adalah firmware OpenWrt 24.10.x kustom yang dirampingkan khusus untuk **Xiaomi Mi Router 4C (R4CM)** dan **Xiaomi Mi Router 3C (R3L)**, dilengkapi daemon monitoring/API ringan berbahasa **Rust (`mikrowrt-daemon`)** yang dikompilasi secara statis (*statically linked*, *soft-float* `MIPS32r2`) agar hemat RAM dan stabil di perangkat ber-RAM 64 MB.

---

## Perangkat yang Didukung & Spesifikasi Target

| Perangkat | Kode Model | Profil OpenWrt | Batas Image | SoC / RAM / Flash |
|---|---|---|---|---|
| **Xiaomi Mi Router 4C** | `R4CM` | `xiaomi_mi-router-4c` | `14976 KB` | MT7628AN / 64 MB / 16 MB SPI NOR |
| **Xiaomi Mi Router 3C** | `R3L` | `xiaomi_miwifi-3c` | `15104 KB` | MT7628AN / 64 MB / 16 MB SPI NOR |

| Komponen | Spesifikasi |
|---|---|
| **Platform OpenWrt** | `ramips/mt76x8` — OpenWrt `24.10.x` (Kernel 6.6) |
| **Arsitektur CPU** | MediaTek MT7628AN (MIPS 24KEc, 580 MHz, **tanpa FPU / soft-float**) |
| **Ukuran Firmware** | ~5.7 MB (`squashfs-sysupgrade.bin` per perangkat) |
| **Ukuran Daemon Rust** | ~515 KB (`527 KB`, batas tegas ≤ 700 KB) |
| **ABI Binary Daemon** | `ELF 32-bit LSB, MIPS32r2, Soft float, statically linked, stripped` |

---

## Fitur Utama

### 1. Firmware OpenWrt Ramping (Tahap 1)
Image dibangun dengan OpenWrt Image Builder memakai profil paket khusus agar RAM 64 MB tetap lega:
- **Ditambahkan:**
  - `sqm-scripts` + `kmod-sched-cake` — antrian pintar (AQM CAKE) untuk anti-*bufferbloat* dan kestabilan latensi.
  - `mwan3` + `iptables-nft` — *multi-WAN load balancing* & *failover* yang kompatibel dengan `firewall4` (`nftables`) di OpenWrt 24.10.
  - `ppp` + `ppp-mod-pppoe` — dukungan penuh WAN **DHCP** maupun **PPPoE** (opsional bisa dibuang jika 100% DHCP).
  - `mikrowrt-daemon` — daemon HTTP API ringan bawaan di `/usr/sbin/mikrowrt-daemon`.
- **Dihapus untuk hemat RAM & Flash:**
  - `-luci`, `-luci-base`, `-uhttpd` (tanpa Web UI LuCI bawaan; manajemen lewat SSH/UCI dan API daemon).
  - `-odhcp6c`, `-odhcpd-ipv6only` (tanpa layanan IPv6 DHCPv6).

### 2. `mikrowrt-daemon` (Rust Native, Zero Dependency)
- Ditulis murni menggunakan Rust `std` (tanpa crate eksternal) dan dikompilasi dengan profil ukuran minimal (`opt-level = "z"`, `lto = true`, `codegen-units = 1`, `panic = "abort"`, `strip = true`).
- **Aman untuk RAM 64 MB:**
  - Maksimal `8` koneksi paralel (`MAX_CONN = 8`) dengan penghitung atomik.
  - Ukuran stack per *worker thread* dibatasi `128 KB`.
  - Timeout baca/tulis socket `3 detik`.
  - Diproteksi oleh `procd` dengan batas virtual memory `16 MB` (`as=16777216`), batas file descriptor `64` (`nofile=64`), dan auto-*respawn*.
- **Keamanan Token Otomatis:**
  - Pada boot pertama (*first boot*), skrip `/etc/uci-defaults/99-mikrowrt` otomatis membuat token acak 48 karakter hex (dari `/dev/urandom` atau kernel UUID CSPRNG), menyimpannya ke UCI dan `/etc/mikrowrt-token` (izin `chmod 600`).
  - Validasi `Authorization: Bearer <token>` memakai perbandingan *constant-time* untuk mencegah *timing attack*.

---

## Struktur Proyek

```text
mikrowrt/
├── .github/
│   └── workflows/
│       └── build.yml               # Cloud build otomatis via GitHub Actions (0% beban PC)
├── daemon-rust/
│   ├── .cargo/config.toml          # Konfigurasi linker target mipsel-unknown-linux-musl
│   ├── Cargo.toml                  # Manifest crate Rust (profil size-optimized)
│   └── src/main.rs                 # Kode sumber HTTP server & pembaca /proc/meminfo + /proc/net/dev
├── openwrt/
│   └── files/                      # Overlay rootfs yang disuntikkan ke dalam firmware .bin
│       └── etc/
│           ├── config/mikrowrt     # Konfigurasi UCI bawaan (enabled, bind, token)
│           ├── init.d/mikrowrt     # Service script procd (limits, respawn, reload triggers)
│           └── uci-defaults/
│               └── 99-mikrowrt     # Generator token acak saat first-boot & enable service
├── scripts/
│   ├── build.sh                    # Skrip build daemon Rust + validasi ELF + OpenWrt Image Builder
│   └── setup-vps.sh                # Skrip setup otomatis untuk VPS Linux x86_64
├── dist/                           # Folder lokal hasil unduhan firmware .bin (di-ignore Git)
├── RECOVERY.md                     # Panduan backup partisi & recovery (Failsafe, TFTP, Breed, UART)
└── README.md                       # Dokumentasi proyek ini
```

---

## Cara Build Firmware

### Opsi 1 — Cloud Build via GitHub Actions (Disarankan, 0% Beban PC)

Proyek ini sudah memiliki workflow CI di [`.github/workflows/build.yml`](.github/workflows/build.yml) yang menggunakan runner **Ubuntu 24.04 x86_64** dan **OpenWrt 24.10.x Official SDK (`ramips/mt76x8`, soft-float musl)** + **OpenWrt Image Builder**.

1. **Build otomatis:** cukup `git push` perubahan ke branch `main` — CI otomatis membangun firmware untuk **4C (`xiaomi_mi-router-4c`)** dan **3C (`xiaomi_miwifi-3c`)** sekaligus.
2. **Build manual dengan opsi kustom:**
   - Buka tab **Actions → Build MikroWrt Firmware (Xiaomi 4C & 3C) → Run workflow**.
   - Atau lewat GitHub CLI:
     ```sh
     # Build kedua perangkat (4C + 3C, support DHCP + PPPoE)
     gh workflow run build.yml

     # Build khusus Xiaomi Mi Router 3C (R3L) saja
     gh workflow run build.yml -f profiles="xiaomi_miwifi-3c"

     # Contoh override tanpa PPPoE (khusus WAN 100% DHCP)
     gh workflow run build.yml \
       -f profiles="xiaomi_miwifi-3c" \
       -f packages="-luci -luci-base -uhttpd -odhcp6c -odhcpd-ipv6only -ppp -ppp-mod-pppoe sqm-scripts kmod-sched-cake mwan3 iptables-nft"
     ```
3. **Unduh hasil firmware `.bin` ke PC lokal:**
   ```sh
   # Ambil ID run terbaru lalu unduh ke folder dist/
   RUN_ID=$(gh run list --limit 1 --json databaseId -q '.[0].databaseId')
   gh run download "$RUN_ID" -n mikrowrt-xiaomi-firmware -D dist
   ```
   Di dalam folder `dist/` akan tersedia:
   - `openwrt-24.10.x-ramips-mt76x8-xiaomi_mi-router-4c-squashfs-sysupgrade.bin` (untuk **Xiaomi 4C / R4CM**)
   - `openwrt-24.10.x-ramips-mt76x8-xiaomi_miwifi-3c-squashfs-sysupgrade.bin` (untuk **Xiaomi 3C / R3L**)
   - `SHA256SUMS.txt` (checksum verifikasi kedua image)
   - `BUILD_INFO.txt` (ringkasan versi, ukuran binary, atribut ELF MIPS soft-float)
   - `openwrt-24.10.x-ramips-mt76x8-*.manifest` (daftar paket terpasang per perangkat)

---

### Opsi 2 — Build di VPS Linux x86_64 (Debian / Ubuntu)

Jika ingin build di VPS sendiri:
```sh
# 1. Pasang dependensi, toolchain, Rust nightly, dan OpenWrt Image Builder
sh scripts/setup-vps.sh

# 2. Aktifkan environment build dan jalankan kompilasi (default: 4C & 3C)
. ~/.mikrowrt-env
sh scripts/build.sh

# Atau bangun satu perangkat saja (misal khusus Xiaomi 3C / R3L):
PROFILE=xiaomi_miwifi-3c sh scripts/build.sh
```
> **Catatan ABI Soft-Float:** Karena kernel OpenWrt 24.10 `ramips/mt76x8` menonaktifkan `CONFIG_MIPS_FP_SUPPORT`, sangat disarankan memakai **OpenWrt 24.10 SDK (`mipsel-openwrt-linux-musl-gcc`)** seperti pada workflow CI agar binary terjamin 100% *soft-float* (`Tag_GNU_MIPS_ABI_FP: Soft float`).

---

## Panduan Flashing ke Xiaomi Mi Router 4C / 3C

> **WAJIB BACA SEBELUM FLASH:**
> 1. Lakukan backup partisi bootloader & EEPROM WiFi (`mtd0`, `mtd1`, `mtd2`) serta simpan salinan firmware OpenWrt resmi untuk rollback. Ikuti langkah lengkap di **[RECOVERY.md](RECOVERY.md)**.
> 2. **Pastikan memilih file `.bin` yang sesuai model router kamu** (`xiaomi_mi-router-4c` untuk 4C/R4CM, atau `xiaomi_miwifi-3c` untuk 3C/R3L). Jangan tertukar!

Asumsi router saat ini sudah menjalankan OpenWrt dan dapat diakses lewat SSH di `192.168.1.1`:

### 1. Verifikasi Checksum di PC
**Windows (PowerShell):**
```powershell
Get-FileHash "dist\openwrt-24.10.8-ramips-mt76x8-*.bin" -Algorithm SHA256
Get-Content "dist\SHA256SUMS.txt"
```
**Linux / macOS:**
```sh
(cd dist && sha256sum -c SHA256SUMS.txt)
```

### 2. Salin Firmware ke Router (`/tmp`)
**Untuk Xiaomi Mi Router 3C (R3L):**
```sh
scp dist/openwrt-24.10.8-ramips-mt76x8-xiaomi_miwifi-3c-squashfs-sysupgrade.bin root@192.168.1.1:/tmp/fw.bin
```
**Untuk Xiaomi Mi Router 4C (R4CM):**
```sh
scp dist/openwrt-24.10.8-ramips-mt76x8-xiaomi_mi-router-4c-squashfs-sysupgrade.bin root@192.168.1.1:/tmp/fw.bin
```

### 3. Verifikasi Ulang & Flash dengan `sysupgrade -n`
```sh
ssh root@192.168.1.1
```
Di dalam shell router:
```sh
# Pastikan hash cocok persis dengan SHA256SUMS.txt
sha256sum /tmp/fw.bin

# Flash tanpa membawa konfigurasi lama (-n mencegah konflik config)
sysupgrade -n /tmp/fw.bin
```
Tunggu ±1–2 menit hingga router selesai reboot. **Jangan cabut daya router selama proses flashing.**

---

## Konfigurasi & Penggunaan Setelah Boot

Setelah router menyala kembali, hubungkan PC ke port LAN dan masuk via SSH:
```sh
ssh root@192.168.1.1
```

### 1. Melihat Token API yang Dibuat Otomatis
Saat boot pertama, skrip `99-mikrowrt` otomatis menghasilkan token acak:
```sh
cat /etc/mikrowrt-token
# atau lewat UCI:
uci get mikrowrt.main.token
```

### 2. Konfigurasi Layanan via UCI (`/etc/config/mikrowrt`)
Format konfigurasi default:
```text
config mikrowrt 'main'
	option enabled '1'
	option bind '192.168.1.1:8080'
	option token '<TOKEN_ACAK_MINIMAL_16_KARAKTER>'
```

Contoh mengubah konfigurasi:
```sh
# Ubah IP/port bind
uci set mikrowrt.main.bind='192.168.1.1:8080'

# Ganti token secara manual (wajib >= 16 karakter)
uci set mikrowrt.main.token='token-rahasia-panjang-minimal-16-karakter'

# Simpan dan muat ulang layanan
uci commit mikrowrt
/etc/init.d/mikrowrt restart
```

### 3. Manajemen Service & Log
```sh
# Cek status proses
pgrep -af mikrowrt-daemon

# Start / stop / restart / reload / disable
/etc/init.d/mikrowrt restart
/etc/init.d/mikrowrt stop
/etc/init.d/mikrowrt disable

# Lihat log layanan
logread -e mikrowrt
```

---

## Referensi HTTP API (`mikrowrt-daemon`)

Daemon mendengarkan secara default di `http://192.168.1.1:8080` (hanya antarmuka LAN).

### 1. `GET /health`
Pemeriksaan kondisi layanan (*health check*). Tidak membutuhkan autentikasi.

```sh
curl -s http://192.168.1.1:8080/health
```
**Response `200 OK`:**
```json
{"status":"ok"}
```

### 2. `GET /metrics`
Mengambil metrik RAM real-time (dari `/proc/meminfo`) dan statistik trafik setiap antarmuka jaringan (dari `/proc/net/dev`). **Wajib** menyertakan header `Authorization: Bearer <TOKEN>`.

```sh
TOKEN="<isi_token_dari_/etc/mikrowrt-token>"
curl -s -H "Authorization: Bearer $TOKEN" http://192.168.1.1:8080/metrics
```
**Response `200 OK`:**
```json
{
  "mem_total_kb": 58432,
  "mem_free_kb": 24108,
  "mem_available_kb": 36240,
  "interfaces": [
    {"name": "lo", "rx_bytes": 1240, "tx_bytes": 1240},
    {"name": "eth0", "rx_bytes": 9823412, "tx_bytes": 4128901},
    {"name": "br-lan", "rx_bytes": 512004, "tx_bytes": 893210}
  ]
}
```

### Daftar Status HTTP

| Status | Kondisi | Body |
|---|---|---|
| `200 OK` | Permintaan valid | JSON hasil |
| `401 Unauthorized` | Token tidak ada / salah pada `GET /metrics` | `{"error":"unauthorized"}` |
| `404 Not Found` | Method atau path tidak dikenali | `{"error":"not found"}` |

---

## Catatan Keamanan

1. **Jangan ekspos port `8080` ke WAN.** Biarkan `option bind` mengarah ke IP LAN (`192.168.1.1:8080`) dan pastikan zona firewall `wan` menolak koneksi masuk. Jika butuh akses jarak jauh, gunakan VPN (misalnya WireGuard) atau SSH tunnel (`ssh -L 8080:192.168.1.1:8080 root@<router>`).
2. **Segera atur password `root` OpenWrt** setelah flash pertama kali (`passwd`).
3. **Token wajib ≥ 16 karakter.** Daemon akan menolak menyala dan mencatat pesan ke syslog jika `MIKROWRT_TOKEN` kosong atau terlalu pendek.

---

## Troubleshooting & Recovery

### Cek Cepat Jika Daemon Tidak Berjalan
```sh
# 1. Periksa apakah token sudah terisi (>= 16 karakter)
uci show mikrowrt

# 2. Periksa log error
logread -e mikrowrt

# 3. Uji jalankan manual di foreground untuk melihat pesan stderr
MIKROWRT_BIND="192.168.1.1:8080" \
MIKROWRT_TOKEN="$(uci get mikrowrt.main.token)" \
/usr/sbin/mikrowrt-daemon
```

### Cek Penggunaan RAM & Flash
```sh
free -h
df -h /overlay
```

### Pemulihan Jika Firmware Bermasalah
Lihat panduan lengkap 3 level pemulihan di **[RECOVERY.md](RECOVERY.md)**:
- **Level 1:** OpenWrt Failsafe Mode (reset overlay / nonaktifkan daemon / rollback via `sysupgrade`).
- **Level 2:** TFTP / Xiaomi MiWiFi Repair Tool atau Breed Web Recovery.
- **Level 3:** Serial UART 3.3V (`115200 8N1`) atau SPI Flash Programmer (`CH341A`).

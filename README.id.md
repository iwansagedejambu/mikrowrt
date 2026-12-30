# MikroWrt — Custom OpenWrt 24.10 untuk Xiaomi Mi Router 4C & 3C

[![Build MikroWrt Firmware](https://github.com/iwansagedejambu/mikrowrt/actions/workflows/build.yml/badge.svg)](https://github.com/iwansagedejambu/mikrowrt/actions/workflows/build.yml)
[![Latest Release](https://img.shields.io/github/v/release/iwansagedejambu/mikrowrt)](https://github.com/iwansagedejambu/mikrowrt/releases)
[![OpenWrt 24.10](https://img.shields.io/badge/OpenWrt-24.10-00B5E2)](https://openwrt.org/)
[![RAM/Flash](https://img.shields.io/badge/RAM%2FFlash-64MB%20%2F%2016MB-success)](#perangkat-yang-didukung--spesifikasi-target)
[![License: MIT](https://img.shields.io/github/license/iwansagedejambu/mikrowrt)](LICENSE)

🇬🇧 [English](README.md) | 🇮🇩 **Bahasa Indonesia**

**MikroWrt** adalah firmware OpenWrt 24.10.x kustom yang dirampingkan khusus untuk **Xiaomi Mi Router 4C (R4CM)** dan **Xiaomi Mi Router 3C (R3L)**, dilengkapi daemon monitoring/API ringan berbahasa **Rust (`mikrowrt-daemon`)**, asisten AI ringan (`mikrowrt-ai` / `clawdget`), Web UI **LuCI Light mode on-demand (`mikrowrt-ui`)**, **SQM CAKE**, **`mwan3`**, serta **Keamanan DNS (DoH + Anti-DNS Leak)** yang dirancang aman untuk keterbatasan **64 MB RAM / 16 MB Flash**.

> Lihat riwayat rilis di [CHANGELOG.md](CHANGELOG.md) dan lisensi di [LICENSE](LICENSE).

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
| **Ukuran Firmware** | ~6.7 MB (`squashfs-sysupgrade.bin` per perangkat, termasuk AI, LuCI Light & DoH) |
| **Ukuran Daemon Rust** | ~515 KB (`527 KB`, batas tegas ≤ 700 KB) |
| **ABI Binary Daemon** | `ELF 32-bit LSB, MIPS32r2, Soft float, statically linked, stripped` |

---

## Panduan Cepat untuk Pemula (Cara Install & Pakai MikroWrt)

Panduan ini dibuat sesederhana mungkin untuk kamu yang belum terbiasa mengoprek router. MikroWrt akan mengganti sistem bawaan Xiaomi Mi Router 4C/3C supaya koneksi lebih stabil (anti-lag) dan bisa diatur lewat AI maupun browser.

### Yang Perlu Disiapkan
- **Laptop/PC** (panduan ini memakai Windows)
- **Kabel LAN** (colok dari laptop ke lubang **LAN** di belakang router, bukan lubang WAN/Internet)
- **Cek stiker di bagian bawah router:** pastikan modelnya **Mi Router 4C (`R4CM`)** atau **Mi Router 3C (`R3L`)** — jangan sampai tertukar!

> **Aturan terpenting:** Selama proses install berlangsung (sekitar 1–2 menit), **jangan cabut listrik router**.

### Langkah 1 — Unduh File Firmware
1. Buka halaman GitHub: [iwansagedejambu/mikrowrt](https://github.com/iwansagedejambu/mikrowrt).
2. Klik menu **Releases** di sebelah kanan (kalau kosong, klik tab **Actions** → pilih yang bertanda centang hijau paling atas → unduh `mikrowrt-xiaomi-firmware` lalu ekstrak file ZIP-nya).
3. Pilih **satu** file `.bin` yang cocok dengan stiker di bawah router kamu:
   - **Router 4C (`R4CM`)** → file yang ada tulisan `mi-router-4c`
   - **Router 3C (`R3L`)** → file yang ada tulisan `miwifi-3c`

### Langkah 2 — Install ke Router
Pilih cara yang sesuai dengan kondisi router kamu saat ini:

#### A. Kalau Router Sudah Pakai OpenWrt (Paling Mudah)
1. Unduh seluruh proyek dari GitHub (klik tombol hijau **Code** → **Download ZIP** → ekstrak di laptop).
2. Masukkan file `.bin` dan `SHA256SUMS.txt` dari Langkah 1 ke dalam folder `dist` (buat folder baru bernama `dist` jika belum ada).
3. Klik kanan di dalam folder proyek → pilih **Open in Terminal / PowerShell**, lalu ketik:
   ```powershell
   .\scripts\flash.ps1
   ```
4. Program akan otomatis mengenali model router kamu dan menyimpan cadangan (*backup*) sistem lama ke folder `backup` buat jaga-jaga.
5. Saat diminta konfirmasi, ketik **`YES`** (huruf besar semua) lalu tekan **Enter**.
6. Tunggu 1–2 menit sampai lampu router berhenti berkedip dan menyala **biru diam**.

#### B. Kalau Router Masih Bawaan Pabrik Xiaomi
Router bawaan Xiaomi masih terkunci, jadi harus dibuka dulu:
1. Gunakan alat gratis bernama [OpenWRTInvasion](https://github.com/acecilia/OpenWRTInvasion) di laptop untuk membuka akses masuk (Telnet/SSH) ke router Xiaomi.
2. Setelah terbuka, ikuti panduan backup partisi di file [RECOVERY.md](RECOVERY.md) (simpan file `Bootloader` dan `factory` ke laptop biar aman kalau suatu saat mau dikembalikan).
3. Kirim file `.bin` ke folder `/tmp/fw.bin` di router, lalu jalankan:
   ```sh
   mtd -r write /tmp/fw.bin OS1
   ```
4. Tunggu 1–2 menit sampai lampu router menyala **biru diam**.

#### C. Kalau Router Sudah Terpasang Breed (Menu Recovery Bahasa Mandarin)
1. Atur IP laptop secara manual ke `192.168.1.2` (Subnet `255.255.255.0`).
2. Cabut listrik router → tekan & tahan tombol **Reset** → colok listrik kembali selama 5 detik sampai lampu berkedip → lepaskan.
3. Buka browser dan kunjungi `http://192.168.1.1`.
4. **Wajib backup dulu:** klik menu **Firmware Backup (固件备份)**, lalu unduh **EEPROM** dan **Full Flash**.
5. Klik menu **Firmware Update (固件更新)**, pilih file `.bin` sesuai model router kamu, lalu pastikan alamat flash-nya benar (**jangan pilih `0x50000` karena bisa menghapus sinyal WiFi!**):
   - **Untuk Xiaomi 3C (`R3L`):** pilih alamat `0x140000`
   - **Untuk Xiaomi 4C (`R4CM`):** pilih alamat `0x160000`
6. Klik tombol **Upload (上传)** → **Konfirmasi (更新)**, lalu tunggu router menyala ulang sendiri.

### Langkah 3 — Atur WiFi, Internet, & AI (Selesai Install!)
Setelah lampu router menyala biru diam, kembalikan pengaturan IP laptop ke otomatis (DHCP), lalu:
1. Buka **Terminal / PowerShell** di laptop, ketik perintah ini lalu tekan **Enter**:
   ```sh
   ssh root@192.168.1.1
   ```
   *(Jika muncul pertanyaan `Are you sure you want to continue connecting?`, ketik `yes` lalu Enter.)*
2. Ketik perintah wizard pengaturan:
   ```sh
   mikrowrt-setup
   ```
3. Kamu tinggal jawab pertanyaan yang muncul di layar *(tekan **Enter** saja kalau mau melewati bagian yang belum perlu)*:
   - Buat password admin router baru
   - Pilih jenis internet dari modem (**DHCP** kalau langsung colok, atau **PPPoE** kalau pakai username/password ISP)
   - Isi nama WiFi (SSID) dan password WiFi (minimal 8 huruf/angka)
   - Isi kecepatan internet rumahmu (misal `30` Mbps download, `10` Mbps upload) biar anti-lag otomatis aktif
   - Isi API Key AI (kalau mau pakai fitur setting lewat AI)
4. **Penting!** Di akhir pengaturan, ketik perintah ini dalam waktu **90 detik** supaya pengaturan tersimpan permanen:
   ```sh
   mikrowrt-confirm
   ```
   *(Kalau lupa atau internet malah putus, tenang saja — router otomatis kembali ke pengaturan sebelumnya setelah 90 detik!)*

### Langkah 4 — Cara Pakai Sehari-hari
- **Mau setting router lewat tampilan browser (LuCI Light on-demand):** Masuk SSH seperti Langkah 3, ketik `mikrowrt-ui on`, lalu buka `http://192.168.1.1` di browser HP/laptop. Tampilan akan otomatis mati lagi setelah 30 menit supaya RAM router tetap ringan.
- **Mau setting atau tanya kondisi router lewat AI:** Masuk SSH lalu ketik `mikrowrt-ai`. Tinggal ketik perintah pakai bahasa Indonesia (misal: `"cek kenapa internet lambat"` atau `"ganti nama WiFi jadi Rumahku"`), lalu ketik `y` jika setuju dengan perintah yang disarankan AI.

---

## Fitur Utama

### 1. Firmware OpenWrt Ramping (Tahap 1)
Image dibangun dengan OpenWrt Image Builder memakai profil paket khusus agar RAM 64 MB tetap lega:
- **Ditambahkan:**
  - `luci-light` + `luci-app-sqm` + `luci-app-mwan3` + `luci-app-https-dns-proxy` — Web UI LuCI super ringan **mode on-demand** (tanpa `luci-ssl`, LAN-only HTTP `192.168.1.1:80`, **mati default saat boot = 0 MB RAM** saat harian; aktifkan kapan saja via `mikrowrt-ui on`).
  - `https-dns-proxy` + `ca-bundle` — DNS-over-HTTPS (DoH) terenkripsi (NextDNS, AdGuard DNS, Cloudflare, Custom) + TLS CA bundle untuk API LLM (tanpa adblock lokal berbasis list besar agar RAM 64 MB tetap lega).
  - `sqm-scripts` + `kmod-sched-cake` — antrian pintar (AQM CAKE) untuk anti-*bufferbloat* dan kestabilan latensi.
  - `mwan3` + `iptables-nft` — *multi-WAN load balancing* & *failover* yang kompatibel dengan `firewall4` (`nftables`) di OpenWrt 24.10.
  - `ppp` + `ppp-mod-pppoe` — dukungan penuh WAN **DHCP** maupun **PPPoE** (opsional bisa dibuang jika 100% DHCP).
  - `mikrowrt-daemon` — daemon HTTP API ringan bawaan di `/usr/sbin/mikrowrt-daemon`.
  - `clawdget` + `mikrowrt-ai` + helper & auto-rollback — asisten konfigurasi router berbasis AI dalam C99 statis (~731 KB, < 1 MB RAM, tanpa Python/Node.js).
- **Dihapus / Dihindari untuk hemat RAM & Flash:**
  - `-odhcp6c`, `-odhcpd-ipv6only` (tanpa layanan IPv6 DHCPv6), tanpa `luci-ssl`, tanpa adblock/banip list lokal besar, tanpa Python/Node.js.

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

### 3. AI-Assisted Router Configuration (`clawdget` + `mikrowrt-ai`)
- Menggunakan **`clawdget`** (pure C99, dikompilasi statis `MIPS32r2 soft-float` dengan `mbedtls` + `libcurl` HTTP/HTTPS-only di CI) tanpa Python, Node.js, maupun LuCI.
- Wrapper `/usr/bin/mikrowrt-ai` memaksa mode konfirmasi `y/n` (memblokir `-y` / `--auto`), memeriksa sinkronisasi jam sistem (RTC/NTP) sebelum TLS, memuat system prompt khusus MikroWrt (`/etc/mikrowrt/ai-system-prompt.txt`), dan menyimpan sesi sementara di `/tmp/mikrowrt-ai` agar tidak membebani Flash 16 MB.
- Dilengkapi mekanisme **Dead-Man's Switch Auto-Rollback 90 detik** (`safe-apply` + `mikrowrt-confirm`) serta helper tervalidasi (`set-sqm`, `set-wifi`, `diag-net`).

---

## Struktur Proyek

```text
mikrowrt/
├── .github/
│   └── workflows/
│       └── build.yml                       # Cloud build otomatis (SDK soft-float, clawdget, daemon, 4C & 3C)
├── daemon-rust/
│   ├── .cargo/config.toml                  # Konfigurasi linker target mipsel-unknown-linux-musl
│   ├── Cargo.toml                          # Manifest crate Rust (profil size-optimized)
│   └── src/main.rs                         # HTTP API (/health, /metrics, /status/summary)
├── openwrt/
│   └── files/                              # Overlay rootfs yang disuntikkan ke dalam firmware .bin
│       ├── etc/
│       │   ├── config/mikrowrt             # Konfigurasi UCI (daemon + AI API base/key/model, chmod 600)
│       │   ├── init.d/mikrowrt             # Service script procd (limits 16 MB, respawn, reload triggers)
│       │   ├── mikrowrt/
│       │   │   └── ai-system-prompt.txt    # System prompt admin MikroWrt dengan pagar keamanan
│       │   └── uci-defaults/
│       │       └── 99-mikrowrt             # Generator token acak first-boot & penegakan izin chmod 600
│       └── usr/
│           ├── bin/
│           │   ├── mikrowrt-ai             # Wrapper aman clawdget (cek NTP/RTC, wajib y/n, blokir -y)
│           │   ├── mikrowrt-confirm        # Konfirmasi perubahan & batalkan timer auto-rollback
│           │   ├── mikrowrt-setup          # Wizard setup interaktif ringan (POSIX ash, < 5 KB)
│           │   └── mikrowrt-ui             # Kontrol Web UI LuCI Light on-demand (on/off/status/boot)
│           └── libexec/mikrowrt/
│               ├── safe-apply              # Dead-man's switch backup & auto-rollback 90 detik
│               ├── set-sqm                 # Helper tervalidasi SQM CAKE (88% kbit/s, overhead, matikan offload)
│               ├── set-wifi                # Helper tervalidasi WiFi 2.4 GHz (WPA2 >= 8 char, country ID)
│               ├── set-dns                 # Helper DoH (NextDNS/AdGuard/Cloudflare/Custom) + Anti-DNS Leak
│               └── diag-net                # Ringkasan diagnostik sistem/jaringan hemat token
├── scripts/
│   ├── build-clawdget.sh                   # Build static slim clawdget (MIPS32r2 soft-float) via OpenWrt SDK
│   ├── build.sh                            # Build daemon Rust + verifikasi ELF + OpenWrt Image Builder
│   ├── flash.sh                            # Flasher otomatis Linux/macOS (detect model, backup MTD, SHA-256)
│   ├── flash.ps1                           # Flasher otomatis Windows PowerShell (binary-exact backup MTD)
│   └── setup-vps.sh                        # Skrip setup otomatis untuk VPS Linux x86_64
├── backup/                                 # Folder lokal auto-backup partisi MTD router (di-ignore Git)
├── dist/                                   # Folder lokal hasil unduhan firmware .bin (di-ignore Git)
├── RECOVERY.md                             # Panduan backup partisi & recovery (Failsafe, TFTP, Breed, UART)
└── README.md                               # Dokumentasi proyek ini
```

---

## Instalasi Cepat (Disarankan)

Cara tercepat dan paling aman untuk memasang MikroWrt ke router yang sudah menjalankan OpenWrt (4C atau 3C):

### Langkah 1 — Unduh & Flash Otomatis dari PC
Firmware siap pakai dipublikasikan otomatis di **GitHub Releases** setiap kali ada tag `v*` (misal `git tag v1.0.0 && git push origin v1.0.0`) atau saat `workflow_dispatch` dijalankan dengan opsi `publish_release: true`.

Kamu cukup menjalankan skrip flasher otomatis yang akan:
1. **Auto-detect model router** (`/tmp/sysinfo/board_name`) dan menolak jika model/file tidak cocok.
2. **Auto-backup partisi kritis** (`u-boot`/`Bootloader` & `factory`/`eeprom`) ke `backup/<model>-<timestamp>/`.
3. **Verifikasi SHA-256 ganda** (lokal vs `SHA256SUMS.txt` dan ulang di router `/tmp/fw.bin`).
4. Meminta konfirmasi eksplisit **`YES`** sebelum menjalankan `sysupgrade -n /tmp/fw.bin`.

**Windows (PowerShell):**
```powershell
# Otomatis unduh release terbaru dari GitHub Releases lalu flash:
.\scripts\flash.ps1 -Latest

# Atau pakai file firmware lokal yang sudah ada di folder dist\:
.\scripts\flash.ps1

# Opsi custom target SSH:
.\scripts\flash.ps1 -Latest -Target root@192.168.1.1
```

**Linux / macOS:**
```sh
# Otomatis unduh release terbaru dari GitHub Releases lalu flash:
sh scripts/flash.sh --latest

# Atau pakai file firmware lokal di folder dist/:
sh scripts/flash.sh

# Opsi custom target SSH:
sh scripts/flash.sh --latest --host root@192.168.1.1
```
> *Catatan:* Jika repo berstatus private, pastikan sudah login `gh auth login` (atau set `GITHUB_TOKEN`) saat memakai `--latest` / `-Latest`. Opsi `--skip-backup` / `-SkipBackup` tersedia hanya jika kamu sudah memiliki salinan backup `mtd0`–`mtd2` sebelumnya.

### Langkah 2 — Jalankan Wizard Setup Interaktif di Router
Tunggu ±1–2 menit hingga router selesai reboot dan LED biru menyala solid, lalu masuk via SSH dan jalankan wizard **`mikrowrt-setup`**:
```sh
ssh root@192.168.1.1
mikrowrt-setup
```
Wizard ringan ini memandu langkah demi langkah (tekan **Enter** di langkah mana pun untuk melewati):
1. **Password root** (`passwd`)
2. **WAN** (`dhcp` atau `pppoe` beserta username/password)
3. **WiFi 2.4 GHz** (SSID, password WPA2 ≥ 8 karakter, channel — lewat `set-wifi`)
4. **SQM CAKE** (kecepatan download/upload ISP dengan pengingat batas ~40–60 Mbps — lewat `set-sqm`)
5. **Keamanan DNS** (DoH NextDNS / AdGuard DNS / Cloudflare + Anti-DNS Leak & opsional `--block-dot` — lewat `set-dns`)
6. **AI Agent** (`ai_api_base`, `ai_api_key`, `ai_model` disimpan aman `chmod 600 /etc/config/mikrowrt`)

Di akhir wizard, perubahan jaringan diterapkan aman via `safe-apply`, token `mikrowrt-daemon` ditampilkan, dan `diag-net` dijalankan otomatis. **Jika koneksi masih normal, jangan lupa jalankan:**
```sh
mikrowrt-confirm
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

     # Contoh override tanpa PPPoE (khusus WAN 100% DHCP, tetap dengan LuCI Light on-demand)
     gh workflow run build.yml \
       -f profiles="xiaomi_miwifi-3c" \
       -f packages="-odhcp6c -odhcpd-ipv6only -ppp -ppp-mod-pppoe ca-bundle luci-light luci-app-sqm luci-app-mwan3 sqm-scripts kmod-sched-cake mwan3 iptables-nft"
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
> 1. Lakukan backup partisi bootloader & EEPROM WiFi (`mtd0`, `mtd1`, `mtd2` / `factory`) serta simpan salinan firmware OpenWrt resmi untuk rollback. Ikuti langkah lengkap di **[RECOVERY.md](RECOVERY.md)**.
> 2. **Pastikan memilih file `.bin` yang sesuai model router kamu** (`xiaomi_mi-router-4c` untuk 4C/R4CM, atau `xiaomi_miwifi-3c` untuk 3C/R3L). Jangan tertukar!

### Verifikasi Checksum di PC (Lakukan Sebelum Flash)
**Windows (PowerShell):**
```powershell
Get-FileHash "dist\openwrt-24.10.8-ramips-mt76x8-*.bin" -Algorithm SHA256
Get-Content "dist\SHA256SUMS.txt"
```
**Linux / macOS:**
```sh
(cd dist && sha256sum -c SHA256SUMS.txt)
```

---

### Skenario A — Dari OpenWrt yang Sudah Terpasang (Disarankan)

Asumsi router saat ini sudah menjalankan OpenWrt dan dapat diakses lewat SSH di `192.168.1.1`:

1. **Salin firmware ke router (`/tmp`):**
   ```sh
   # Untuk Xiaomi Mi Router 3C (R3L):
   scp dist/openwrt-24.10.8-ramips-mt76x8-xiaomi_miwifi-3c-squashfs-sysupgrade.bin root@192.168.1.1:/tmp/fw.bin

   # Untuk Xiaomi Mi Router 4C (R4CM):
   scp dist/openwrt-24.10.8-ramips-mt76x8-xiaomi_mi-router-4c-squashfs-sysupgrade.bin root@192.168.1.1:/tmp/fw.bin
   ```
2. **Verifikasi ulang checksum di router lalu flash dengan `sysupgrade -n`:**
   ```sh
   ssh root@192.168.1.1
   ```
   ```sh
   # Pastikan hash cocok persis dengan SHA256SUMS.txt
   sha256sum /tmp/fw.bin

   # Flash tanpa membawa konfigurasi lama (-n mencegah konflik config)
   sysupgrade -n /tmp/fw.bin
   ```
   Tunggu ±1–2 menit hingga router selesai reboot. **Jangan cabut daya router selama proses flashing.**

---

### Skenario B — Dari Firmware Stok Xiaomi (MiWiFi)

Jika router masih memakai firmware bawaan Xiaomi (belum ada OpenWrt/Breed):

1. **Buka akses Telnet/SSH pada firmware stok** menggunakan tool exploit yang sesuai dengan versi firmware MiWiFi (umumnya [OpenWRTInvasion](https://github.com/acecilia/OpenWRTInvasion) untuk Mi Router 4C & 3C).
2. **Masuk ke shell router dan cek daftar partisi MTD:**
   ```sh
   cat /proc/mtd
   ```
   Pastikan terlihat partisi `OS1` (firmware) serta `Bootloader`/`u-boot` dan `factory`/`eeprom`.
3. **Backup seluruh partisi kritikal ke PC** (terutama `Bootloader` dan `factory` — lihat [RECOVERY.md](RECOVERY.md)) sebelum menulis apa pun.
4. **Kirim file `.bin` sesuai model ke `/tmp/fw.bin`** (via `scp`, `curl`, `wget`, atau FTP lokal), verifikasi SHA-256, lalu tulis langsung ke partisi `OS1`:
   ```sh
   # Verifikasi ukuran & checksum terlebih dahulu
   ls -lh /tmp/fw.bin

   # Flash ke partisi firmware OS1 lalu otomatis reboot
   mtd -r write /tmp/fw.bin OS1
   ```
   Tunggu 1–2 menit sampai LED berubah biru solid (OpenWrt aktif di `192.168.1.1`).

---

### Skenario C — Melalui Breed Bootloader

> **PERINGATAN OFFSET FLASH BREED:** Layout partisi OpenWrt 24.10 untuk Xiaomi 3C dan 4C memiliki offset firmware yang **berbeda** dari default Breed (`0x50000`). **Jangan pernah** flash ke alamat `0x50000` karena alamat tersebut adalah partisi `factory` (kalibrasi WiFi & MAC address) pada 3C!

| Model Router | Offset Partisi `firmware` (OpenWrt 24.10) | Offset `factory` (WiFi EEPROM — Jangan Ditimpa!) |
|---|---|---|
| **Xiaomi Mi Router 3C (R3L)** | `0x140000` (`15104 KB`) | `0x50000` (`64 KB`) |
| **Xiaomi Mi Router 4C (R4CM)** | `0x160000` (`14976 KB`) | `0x40000` (`64 KB`) |

Langkah flashing lewat Breed:
1. Set IP statis PC ke `192.168.1.2` (subnet `255.255.255.0`), hubungkan kabel LAN ke port LAN router.
2. Cabut daya router, tekan & tahan tombol **Reset**, colokkan daya kembali selama ±5 detik hingga LED berkedip, lalu lepaskan.
3. Buka browser ke `http://192.168.1.1`.
4. **Lakukan backup terlebih dahulu** di menu **固件备份 (Firmware Backup)** → unduh **EEPROM** dan **编程器固件 (Full Flash)**.
5. Di menu **固件更新 (Firmware Update)** → centang **固件 (Firmware)** → pilih file `.bin` sesuai model router:
   - Pilih layout partisi **Xiaomi (小米 / MiWiFi)** yang cocok dengan offset model router di tabel atas (`0x140000` untuk 3C, `0x160000` untuk 4C), **atau** gunakan opsi *Custom Flash Layout* sesuai offset tersebut.
   - Jika memakai menu **环境变量编辑 (Environment Variables)** di Breed untuk menentukan alamat boot, pastikan `autoboot.command` mengarah ke offset yang sesuai (`boot flash 0x140000` untuk 3C atau `boot flash 0x160000` untuk 4C).
6. Klik **上传 (Upload)** → konfirmasi **更新 (Update)** dan tunggu hingga router reboot otomatis.

---

## Indikator LED (Xiaomi 4C vs Xiaomi 3C)

Status LED mengikuti definisi *Device Tree* resmi OpenWrt 24.10:

| Kondisi Router | Xiaomi Mi Router 4C (R4CM) | Xiaomi Mi Router 3C (R3L) |
|---|---|---|
| **Booting** | LED Power **Kuning** berkedip | LED Status **Oranye / Amber** berkedip |
| **Failsafe Mode** | LED Power **Kuning** berkedip cepat | LED Status **Merah** berkedip cepat |
| **Normal / Aktif** | LED Power **Biru** menyala solid (+ LED WAN **Biru**) | LED Status **Biru** menyala solid |
| **Sedang Upgrade (`sysupgrade`)** | LED Power **Kuning** berkedip | LED Status **Oranye / Amber** berkedip |

---

## Konfigurasi & Penggunaan Setelah Boot

Kamu bisa mengatur MikroWrt lewat **3 cara**: wizard interaktif (`mikrowrt-setup`), **Web UI LuCI Light on-demand (`mikrowrt-ui on`)**, atau SSH + UCI / `mikrowrt-ai`. Setelah router menyala, hubungkan PC ke port LAN dan masuk via SSH:
```sh
ssh root@192.168.1.1
```

### Web UI LuCI Light (Mode On-Demand — 0 MB RAM Saat Tidak Dipakai)
Firmware ini menyertakan `luci-light`, `luci-app-sqm`, dan `luci-app-mwan3` (tanpa `luci-ssl`, hanya LAN HTTP di `192.168.1.1:80`). Secara bawaan **`uhttpd` dinonaktifkan saat boot** agar seluruh RAM 64 MB fokus untuk WiFi, SQM CAKE, dan `mwan3`.

Nyalakan Web UI hanya saat dibutuhkan lewat perintah **`mikrowrt-ui`**:
```sh
# Nyalakan LuCI selama 30 menit (default), otomatis mati setelah waktu habis
mikrowrt-ui on

# Atau tentukan durasi khusus, misal 15 menit:
mikrowrt-ui on 15

# Cek status LuCI & sisa waktu auto-stop:
mikrowrt-ui status

# Matikan segera setelah selesai (kembali 0 MB RAM):
mikrowrt-ui off

# Opsional: aktifkan / matikan permanen setiap boot
mikrowrt-ui enable-boot
mikrowrt-ui disable-boot
```
Setelah menjalankan `mikrowrt-ui on`, buka browser ke **`http://192.168.1.1`** (login user `root` dengan password yang diatur via `passwd` / `mikrowrt-setup`):
- **Atur SSID, Password & Channel WiFi:** menu **Network → Wireless**
- **Atur SQM CAKE (anti-bufferbloat):** menu **Network → SQM QoS**
- **Atur Multi-WAN Failover / Load Balance:** menu **Network → MultiWAN Manager (`mwan3`)**
- **Atur DNS-over-HTTPS (DoH):** menu **Services → HTTPS DNS Proxy**

> *Catatan:* Setelah selesai mengatur lewat browser, jalankan `mikrowrt-ui off` (atau tunggu auto-stop) agar RAM kembali lega.

### 1. Pengaturan Awal Wajib (Password, WAN, & WiFi)
```sh
# 1) Pasang password root SSH
passwd

# 2) Contoh WAN PPPoE (lewati jika WAN memakai DHCP bawaan)
uci set network.wan.proto='pppoe'
uci set network.wan.username='user-isp@domain'
uci set network.wan.password='password-isp'
uci commit network
/etc/init.d/network reload

# 3) Aktifkan WiFi 2.4 GHz (bawaan OpenWrt dalam kondisi disabled)
uci set wireless.radio0.disabled='0'
uci set wireless.radio0.country='ID'
uci set wireless.default_radio0.ssid='MikroWrt-AP'
uci set wireless.default_radio0.encryption='psk2'
uci set wireless.default_radio0.key='PasswordWiFiMinimal8Karakter'
uci commit wireless
wifi reload
```

### 2. Melihat Token API yang Dibuat Otomatis
Saat boot pertama, skrip `99-mikrowrt` otomatis menghasilkan token acak:
```sh
cat /etc/mikrowrt-token
# atau lewat UCI:
uci get mikrowrt.main.token
```

### 3. Konfigurasi `mikrowrt-daemon` via UCI (`/etc/config/mikrowrt`)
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

### 4. Manajemen Service & Log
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

## Konfigurasi SQM CAKE & Multi-WAN (`mwan3`) via UCI

### 1. Mengaktifkan SQM CAKE (Anti-Bufferbloat)
Ganti nilai `download` dan `upload` menjadi sekitar **85–90% dari kecepatan riil ISP** dalam satuan **kbit/s** (misal koneksi 30 Mbps download / 10 Mbps upload → `27000` / `9000`), dan sesuaikan `interface` (`wan` / `eth0.2` untuk DHCP, atau `pppoe-wan` untuk PPPoE):

```sh
# Cek nama device WAN aktual (misal eth0.2 atau pppoe-wan)
ip route show default

# Konfigurasi SQM dengan qdisc CAKE
uci set sqm.eth1=queue
uci set sqm.eth1.enabled='1'
uci set sqm.eth1.interface='pppoe-wan'       # ganti ke nama interface WAN kamu
uci set sqm.eth1.download='27000'            # kbit/s (~90% speed download)
uci set sqm.eth1.upload='9000'               # kbit/s (~90% speed upload)
uci set sqm.eth1.qdisc='cake'
uci set sqm.eth1.script='piece_of_cake.qos'
uci set sqm.eth1.linklayer='ethernet'
uci set sqm.eth1.overhead='44'               # 44 untuk Fiber/PPPoE, 18 untuk Ethernet/DHCP murni
uci set sqm.eth1.debug_logging='0'
uci set sqm.eth1.verbosity='5'
uci commit sqm

/etc/init.d/sqm enable
/etc/init.d/sqm restart

# Verifikasi CAKE aktif di interface WAN
tc -s qdisc show dev pppoe-wan
```
> **Catatan performa MT7628AN:** CPU 580 MHz single-core MT7628AN umumnya mampu menangani CAKE dengan nyaman hingga sekitar **40–60 Mbps** total trafik. Jika koneksi > 60 Mbps dan CPU mencapai 100%, pertimbangkan menurunkan limit atau menonaktifkan `software flow offloading` saat memakai SQM (SQM tidak berjalan bersama flow offloading).

### 2. Konfigurasi `mwan3` (Multi-WAN Failover / Load Balancing)
Firmware ini sudah menyertakan `mwan3` beserta `iptables-nft` (kompatibel dengan `firewall4`).

**Langkah 1 — Pastikan setiap interface WAN punya `metric` unik di `/etc/config/network`:**
```sh
uci set network.wan.metric='10'
uci set network.wan2.metric='20'   # contoh interface WAN kedua (misal VLAN port LAN yang diubah jadi WAN2)
uci commit network
/etc/init.d/network reload
```

**Langkah 2 — Konfigurasi tracking & policy di `/etc/config/mwan3`:**
```sh
# Definisikan interface WAN utama (wan) dan cadangan (wan2)
uci set mwan3.wan=interface
uci set mwan3.wan.enabled='1'
uci set mwan3.wan.family='ipv4'
uci set mwan3.wan.initial_state='online'
uci del mwan3.wan.track_ip 2>/dev/null || true
uci add_list mwan3.wan.track_ip='1.1.1.1'
uci add_list mwan3.wan.track_ip='8.8.8.8'
uci set mwan3.wan.reliability='1'
uci set mwan3.wan.count='1'
uci set mwan3.wan.timeout='2'
uci set mwan3.wan.interval='5'
uci set mwan3.wan.down='3'
uci set mwan3.wan.up='3'

uci set mwan3.wan2=interface
uci set mwan3.wan2.enabled='1'
uci set mwan3.wan2.family='ipv4'
uci set mwan3.wan2.initial_state='online'
uci del mwan3.wan2.track_ip 2>/dev/null || true
uci add_list mwan3.wan2.track_ip='1.1.1.1'
uci add_list mwan3.wan2.track_ip='8.8.8.8'
uci set mwan3.wan2.reliability='1'
uci set mwan3.wan2.count='1'
uci set mwan3.wan2.timeout='2'
uci set mwan3.wan2.interval='5'
uci set mwan3.wan2.down='3'
uci set mwan3.wan2.up='3'

# Member (untuk failover: metric berbeda; untuk load-balance: metric sama, atur weight)
uci set mwan3.wan_m1_w3=member
uci set mwan3.wan_m1_w3.interface='wan'
uci set mwan3.wan_m1_w3.metric='1'
uci set mwan3.wan_m1_w3.weight='3'

uci set mwan3.wan2_m2_w1=member
uci set mwan3.wan2_m2_w1.interface='wan2'
uci set mwan3.wan2_m2_w1.metric='2'
uci set mwan3.wan2_m2_w1.weight='1'

# Policy failover (utama wan, otomatis pindah ke wan2 jika wan putus)
uci set mwan3.wan_failover=policy
uci del mwan3.wan_failover.use_member 2>/dev/null || true
uci add_list mwan3.wan_failover.use_member='wan_m1_w3'
uci add_list mwan3.wan_failover.use_member='wan2_m2_w1'
uci set mwan3.wan_failover.last_resort='default'

# Arahkan seluruh trafik IPv4 default ke policy wan_failover
uci set mwan3.default_rule_v4=rule
uci set mwan3.default_rule_v4.dest_ip='0.0.0.0/0'
uci set mwan3.default_rule_v4.family='ipv4'
uci set mwan3.default_rule_v4.proto='all'
uci set mwan3.default_rule_v4.use_policy='wan_failover'

uci commit mwan3
/etc/init.d/mwan3 enable
/etc/init.d/mwan3 restart
```

**Langkah 3 — Pantau status Multi-WAN:**
```sh
mwan3 status
mwan3 interfaces
```

---

## Keamanan DNS (DoH + Anti-DNS Leak)

MikroWrt menyertakan **`https-dns-proxy`** (dan `luci-app-https-dns-proxy`) untuk mengenkripsi seluruh kueri DNS melalui **DNS-over-HTTPS (DoH)** tanpa memakan RAM 64 MB untuk daftar adblock lokal (filtering iklan/tracker/malware dilakukan di cloud lewat NextDNS atau AdGuard DNS).

Helper `/usr/libexec/mikrowrt/set-dns` mengonfigurasi secara otomatis:
- `https-dns-proxy` mendengarkan di `127.0.0.1:5053` (`force_dns='0'` & `dnsmasq_config_update='-'` agar tidak bentrok).
- `dnsmasq` memakai `noresolv='1'`, `localuse='1'`, `server='127.0.0.1#5053'`, pengecualian khusus NTP (`/pool.ntp.org/1.1.1.1` & `/pool.ntp.org/8.8.8.8` agar sinkronisasi jam cold-boot tanpa baterai RTC tidak terjebak *chicken-and-egg* TLS), dan `network.wan.peerdns='0'` (DNS ISP tidak bocor).
- **Anti-DNS Leak (`firewall4`):** DNAT paksa semua trafik LAN TCP/UDP port `53` ke router (`mikrowrt_dns_redirect`), sehingga perangkat yang memakai DNS hardcoded (`8.8.8.8`, dll.) tetap diarahkan lewat DoH router.
- **Opsional `--block-dot`:** menambahkan rule `REJECT` TCP/UDP port `853` (`mikrowrt_block_dot`) agar klien tidak bisa melewati filter lewat DNS-over-TLS.

### Contoh Perintah `set-dns`
```sh
# 1. NextDNS (ganti abc123 dengan Profile ID dari my.nextdns.io)
/usr/libexec/mikrowrt/set-dns nextdns abc123 --block-dot

# 2. AdGuard DNS (publik default — blokir iklan & tracker gratis)
/usr/libexec/mikrowrt/set-dns adguard --block-dot

# 3. AdGuard DNS (dengan Custom Profile ID pribadi)
/usr/libexec/mikrowrt/set-dns adguard myprofile123 --block-dot

# 4. Cloudflare DoH (1.1.1.1)
/usr/libexec/mikrowrt/set-dns cloudflare --block-dot

# 5. Resolver DoH kustom
/usr/libexec/mikrowrt/set-dns custom https://dns.quad9.net/dns-query 9.9.9.9,149.112.112.112 --block-dot

# 6. Matikan DoH & kembalikan DNS bawaan ISP
/usr/libexec/mikrowrt/set-dns off
```
Status DoH dan aturan anti-DNS leak dapat dicek cepat lewat `/usr/libexec/mikrowrt/diag-net` (baris `[DNS]`) atau diminta langsung lewat `mikrowrt-ai` (misal: `mikrowrt-ai "aktifkan AdGuard DNS dengan block DoT"`).

---

## AI-Assisted Router Configuration (`mikrowrt-ai`)

MikroWrt menyertakan asisten AI ringan (`clawdget`) yang dibungkus wrapper aman **`mikrowrt-ai`** sehingga kamu bisa mendiagnosis dan mengatur router lewat bahasa natural langsung dari SSH — tanpa Python, Node.js, maupun LuCI.

### 1. Setup API Key LLM di UCI (`/etc/config/mikrowrt`)
Mendukung semua API OpenAI-compatible (DeepSeek, OpenRouter, OpenAI, Gemini OpenAI-compatible endpoint, dll.):

**Contoh DeepSeek:**
```sh
uci set mikrowrt.main.ai_api_base='https://api.deepseek.com/v1'
uci set mikrowrt.main.ai_api_key='sk-ISI_API_KEY_KAMU'
uci set mikrowrt.main.ai_model='deepseek-chat'
uci commit mikrowrt
chmod 600 /etc/config/mikrowrt
```

**Contoh OpenRouter:**
```sh
uci set mikrowrt.main.ai_api_base='https://openrouter.ai/api/v1'
uci set mikrowrt.main.ai_api_key='sk-or-v1-ISI_API_KEY_KAMU'
uci set mikrowrt.main.ai_model='google/gemini-2.5-flash'
uci commit mikrowrt
chmod 600 /etc/config/mikrowrt
```

**Contoh Google Gemini (OpenAI-compatible endpoint):**
```sh
uci set mikrowrt.main.ai_api_base='https://generativelanguage.googleapis.com/v1beta/openai'
uci set mikrowrt.main.ai_api_key='AIzaSy-ISI_API_KEY_KAMU'
uci set mikrowrt.main.ai_model='gemini-2.5-flash'
uci commit mikrowrt
chmod 600 /etc/config/mikrowrt
```

> **Keamanan:** File `/etc/config/mikrowrt` diproteksi `chmod 600` (hanya `root`). Pastikan tidak membagikan output `uci show mikrowrt` yang berisi `ai_api_key` atau `token`.

### 2. Contoh Penggunaan `mikrowrt-ai`
Sebelum terhubung ke API, `mikrowrt-ai` otomatis:
1. Memastikan flag `-y` / `--auto` **diblokir** (konfirmasi `y/n` selalu wajib untuk setiap perintah shell).
2. Memeriksa sinkronisasi jam sistem (RTC/NTP — otomatis menjalankan `ntpd` jika tahun < 2025 agar verifikasi TLS/HTTPS tidak gagal).
3. Menyuntikkan system prompt admin MikroWrt (`/etc/mikrowrt/ai-system-prompt.txt`).

```sh
# Uji konektivitas & validitas API key + TLS
mikrowrt-ai doctor

# Mode one-shot (cek kesehatan jaringan menggunakan diag-net)
mikrowrt-ai "Cek kondisi RAM, WAN, SQM, dan log error terakhir di router ini"

# Minta AI mengatur SQM CAKE untuk internet 30/10 Mbps PPPoE
mikrowrt-ai "Atur SQM CAKE untuk paket internet 30 Mbps download dan 10 Mbps upload via PPPoE"

# Minta AI mengganti SSID & password WiFi 2.4 GHz
mikrowrt-ai "Ganti WiFi 2.4GHz jadi SSID RumahCepat channel 6 dengan password yang aman"

# Mode interaktif (REPL)
mikrowrt-ai
```

### 3. Mekanisme Auto-Rollback (Dead-Man's Switch 90 Detik)
Setiap perubahan UCI kritis (`network`, `wireless`, `firewall`, `sqm`) diterapkan melalui `/usr/libexec/mikrowrt/safe-apply`:
1. Seluruh `/etc/config/` di-backup ke `/tmp/mikrowrt-rollback/config/` sebelum `uci commit`.
2. Perubahan di-commit dan layanan terkait di-reload.
3. Timer latar belakang **90 detik** (tahan `SIGHUP` bila SSH putus) berjalan otomatis.
4. **Jika koneksi kamu masih normal**, jalankan perintah konfirmasi sebelum 90 detik habis:
   ```sh
   mikrowrt-confirm
   ```
5. **Jika koneksi terputus / salah konfigurasi** dan `mikrowrt-confirm` tidak dijalankan dalam 90 detik, router **otomatis mengembalikan `/etc/config/` dari backup** dan me-reload `network`, `wireless`, `firewall`, serta `sqm`.

```sh
# Cek sisa waktu timer rollback aktif
/usr/libexec/mikrowrt/safe-apply --status

# Contoh pemakaian manual setelah uci set (sebelum uci commit)
uci set firewall.@defaults[0].synflood_protect='1'
/usr/libexec/mikrowrt/safe-apply firewall
# ...uji koneksi, lalu:
mikrowrt-confirm
```

### 4. Helper Script Tervalidasi (`/usr/libexec/mikrowrt/`)
Selain dipanggil oleh AI, helper script ini bisa langsung dijalankan lewat SSH:

| Script | Kegunaan | Contoh Pemakaian |
|---|---|---|
| `diag-net` | Ringkasan diagnostik hemat token (RAM, uptime, WAN/mwan3, SQM, ping DNS, 10 error log terakhir) | `/usr/libexec/mikrowrt/diag-net` |
| `set-sqm` | Atur SQM CAKE otomatis (88% kbit/s, overhead 44 PPPoE / 18 DHCP, nonaktifkan flow offloading + `safe-apply`) | `/usr/libexec/mikrowrt/set-sqm 30 10 pppoe` |
| `set-wifi` | Atur WiFi 2.4 GHz (validasi WPA2 ≥ 8 karakter, country `ID`, channel `auto`/1–13 + `safe-apply`) | `/usr/libexec/mikrowrt/set-wifi "RumahCepat" "Rahasia12345" 6` |
| `set-dns` | Atur DoH (`https-dns-proxy`: NextDNS / AdGuard / Cloudflare / Custom) + Anti-DNS Leak (`mikrowrt_dns_redirect` & `--block-dot`) | `/usr/libexec/mikrowrt/set-dns nextdns abc123 --block-dot` |
| `safe-apply` | Backup `/etc/config/`, commit & reload subsistem kritis dengan auto-rollback 90 detik | `/usr/libexec/mikrowrt/safe-apply network firewall` |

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

### 3. `GET /status/summary`
Mengambil ringkasan ringan status sistem (uptime, load average dari `/proc/loadavg`, RAM, dan jumlah DHCP lease aktif dari `/tmp/dhcp.leases`). **Wajib** menyertakan header `Authorization: Bearer <TOKEN>`.

```sh
TOKEN="$(cat /etc/mikrowrt-token)"
curl -s -H "Authorization: Bearer $TOKEN" http://192.168.1.1:8080/status/summary
```
**Response `200 OK`:**
```json
{
  "uptime_sec": 3842,
  "loadavg": [0.12, 0.08, 0.05],
  "mem_total_kb": 58432,
  "mem_free_kb": 24108,
  "mem_available_kb": 36240,
  "dhcp_leases": 4
}
```

### Daftar Status HTTP

| Status | Kondisi | Body |
|---|---|---|
| `200 OK` | Permintaan valid | JSON hasil |
| `401 Unauthorized` | Token tidak ada / salah pada `GET /metrics` atau `GET /status/summary` | `{"error":"unauthorized"}` |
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

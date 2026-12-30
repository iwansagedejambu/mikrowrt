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

Karena firmware ini **tidak menyertakan LuCI**, seluruh konfigurasi dilakukan lewat SSH + UCI. Setelah router menyala, hubungkan PC ke port LAN dan masuk via SSH:
```sh
ssh root@192.168.1.1
```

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

# Panduan Backup & Recovery — Xiaomi Mi Router 4C (R4CM) & 3C (R3L)

Xiaomi Mi Router 4C (R4CM) dan Xiaomi Mi Router 3C (R3L) menggunakan U-Boot bawaan yang **tidak memiliki Web UI recovery** seperti router dengan Breed/PB-Boot (kecuali kamu sudah mem-flash Breed sebelumnya). Lakukan seluruh langkah pra-flash di bawah ini sebelum menguji firmware custom.

---

## 1. Checklist Wajib Sebelum Flash (Dari OpenWrt Saat Ini)

1. **Catat versi firmware asal yang sedang berjalan:**
   ```sh
   cat /etc/openwrt_release
   uname -a
   cat /proc/mtd
   ```
2. **Simpan salinan firmware OpenWrt resmi (`sysupgrade.bin`)** yang terbukti berjalan normal di PC sesuai model router untuk rollback cepat:
   - **Xiaomi Mi Router 4C (R4CM):** `openwrt-24.10.x-ramips-mt76x8-xiaomi_mi-router-4c-squashfs-sysupgrade.bin`
   - **Xiaomi Mi Router 3C (R3L):** `openwrt-24.10.x-ramips-mt76x8-xiaomi_miwifi-3c-squashfs-sysupgrade.bin`
3. **Backup partisi kritikal (Bootloader, Config, Factory/WiFi EEPROM)** ke PC via SSH:
   ```sh
   # Jalankan di router untuk melihat daftar partisi (biasanya mtd0=u-boot, mtd1=u-boot-env, mtd2=factory)
   cat /proc/mtd
   ```
   ```sh
   # Tarik backup dari PC (sesuaikan nomor mtd dengan output /proc/mtd)
   ssh root@192.168.1.1 "dd if=/dev/mtd0" > backup_mtd0_uboot.bin
   ssh root@192.168.1.1 "dd if=/dev/mtd1" > backup_mtd1_uboot_env.bin
   ssh root@192.168.1.1 "dd if=/dev/mtd2" > backup_mtd2_factory_eeprom.bin
   ```
   > **Penting:** Partisi `factory` berisi kalibrasi radio WiFi MT7628 & MAC address unik perangkat. Jangan pernah kehilangan file ini.

4. **Saat flash Tahap 1 pertama kali**, gunakan file yang **persis sesuai model router** dengan flag `-n`:
   ```sh
   # Untuk Xiaomi Mi Router 4C (R4CM):
   sysupgrade -n /tmp/openwrt-*-xiaomi_mi-router-4c-squashfs-sysupgrade.bin

   # Untuk Xiaomi Mi Router 3C (R3L):
   sysupgrade -n /tmp/openwrt-*-xiaomi_miwifi-3c-squashfs-sysupgrade.bin
   ```
   Flag `-n` mencegah konfigurasi lama bentrok dengan image Tahap 1. **Jangan pernah mem-flash image 4C ke 3C atau sebaliknya** karena layout partisi & GPIO/LED berbeda.

---

## 2. Prosedur Recovery Jika Firmware Bermasalah

### Level 1 — OpenWrt Failsafe Mode (Kernel & RootFS masih boot, tapi jaringan/config rusak)
1. Set IP statis PC ke `192.168.1.2`, subnet mask `255.255.255.0`, hubungkan kabel LAN ke port LAN router.
2. Nyalakan router. Saat LED mulai berkedip setelah fase power-on (~2–5 detik), tekan & lepas tombol **Reset** berulang kali hingga LED berkedip cepat (pada 3C/R3L LED berubah **merah berkedip cepat**, menandakan masuk Failsafe Mode).
3. Masuk via SSH ke `192.168.1.1` (tanpa password):
   ```sh
   ssh root@192.168.1.1
   ```
4. Mount overlay untuk perbaikan atau reset total ke bawaan image:
   ```sh
   mount_root
   # Opsi A: Nonaktifkan mikrowrt-daemon saja
   /etc/init.d/mikrowrt disable
   reboot -f

   # Opsi B: Factory reset konfigurasi overlay
   firstboot -y && reboot -f
   ```
5. Untuk rollback ke firmware resmi dari Failsafe Mode:
   ```sh
   # Dari PC (sesuaikan nama file dengan model router: xiaomi_mi-router-4c atau xiaomi_miwifi-3c):
   scp openwrt-24.10.x-ramips-mt76x8-<profil>-squashfs-sysupgrade.bin root@192.168.1.1:/tmp/fw.bin
   # Di router:
   sysupgrade -n /tmp/fw.bin
   ```

### Level 2 — TFTP / Xiaomi MiWiFi Repair Tool (Kernel gagal boot, tapi U-Boot masih hidup)
- Jika masih memakai **U-Boot stok Xiaomi**:
  1. Unduh firmware stok Xiaomi sesuai model (`.bin` resmi untuk 4C/R4CM atau 3C/R3L) dan **MiWiFi Repair Tool** (atau siapkan TFTP server di IP `192.168.31.100`).
  2. Cabut daya router, tekan & tahan tombol **Reset**, colokkan daya hingga LED oranye berkedip cepat, lalu jalankan transfer TFTP dari PC ke port LAN.
  3. Setelah kembali ke firmware stok Xiaomi, flash ulang OpenWrt resmi melalui prosedur instalasi awal.
- Jika memakai **Breed bootloader**:
  1. Tahan tombol **Reset** saat menyalakan router ~5 detik.
  2. Buka `http://192.168.1.1` dari PC (IP statis `192.168.1.2`) dan unggah file `sysupgrade.bin` resmi.

### Level 3 — Hard Brick (Bootloader rusak / tidak merespons TFTP)
- **Serial UART 3.3V** (baudrate `115200 8N1` pada pin TX/RX/GND PCB) untuk mengakses konsol U-Boot dan memuat image via `tftpboot`.
- **SPI Flash Programmer (CH341A + SOIC8 clip)** langsung ke chip SPI NOR 16 MB untuk memulihkan dump penuh (termasuk `backup_mtd0_uboot.bin` dan `backup_mtd2_factory_eeprom.bin`).

# MikroWrt

**Ultra-lightweight OpenWrt 24.10 custom firmware for Xiaomi Mi Router 4C & 3C (MT7628AN, 64MB RAM / 16MB Flash)**

[![Build MikroWrt Firmware](https://github.com/iwansagedejambu/mikrowrt/actions/workflows/build.yml/badge.svg)](https://github.com/iwansagedejambu/mikrowrt/actions/workflows/build.yml)
[![Latest Release](https://img.shields.io/github/v/release/iwansagedejambu/mikrowrt)](https://github.com/iwansagedejambu/mikrowrt/releases)
[![OpenWrt 24.10](https://img.shields.io/badge/OpenWrt-24.10-00B5E2)](https://openwrt.org/)
[![RAM/Flash](https://img.shields.io/badge/RAM%2FFlash-64MB%20%2F%2016MB-success)](#supported-devices)
[![License: MIT](https://img.shields.io/github/license/iwansagedejambu/mikrowrt)](LICENSE)

🇬🇧 **English** | 🇮🇩 [Bahasa Indonesia](README.id.md)

---

**MikroWrt** turns budget MediaTek **MT7628AN** routers (64 MB RAM / 16 MB SPI Flash) into fast, anti-bufferbloat, encrypted-DNS gateways with an optional **on-demand LuCI Web UI**, a **zero-dependency Rust API daemon**, a **pure-C99 AI configuration assistant**, and a **90-second dead-man's switch auto-rollback** — all built 100% in the cloud via GitHub Actions with verified `MIPS32r2` *soft-float* binaries.

---

## Key Features

- **Zero-Dependency Rust Daemon (`mikrowrt-daemon` — ~515 KB):** Pure Rust `std`, statically linked `MIPS32r2` *soft-float*, capped at 8 concurrent connections, 128 KB worker stack, and `procd` 16 MB virtual memory guard. Auto-generates a per-device Bearer token on first boot (`/etc/mikrowrt-token`, `chmod 600`) with constant-time auth.
- **AI-Assisted Configuration (`mikrowrt-ai` / `clawdget`):** Pure C99 static *soft-float* agent (~731 KB, < 1 MB RAM, **no Python or Node.js**). Connects to any OpenAI-compatible API (DeepSeek, OpenRouter, OpenAI, Gemini) with mandatory `y/n` confirmation (blocks `-y`), automatic RTC/NTP clock sync checks before TLS, tmpfs session storage (`/tmp/mikrowrt-ai`), and a guardrailed system prompt.
- **On-Demand Web UI (`luci-light` + `mikrowrt-ui` — 0 MB RAM at Idle):** Includes `luci-light`, `luci-app-sqm`, `luci-app-mwan3`, and `luci-app-https-dns-proxy` (LAN-only HTTP `192.168.1.1:80`, no `luci-ssl`). Disabled & stopped by default on boot; start anytime with `mikrowrt-ui on [minutes]` (auto-stops after 30 min) or toggle boot behavior via `mikrowrt-ui enable-boot` / `disable-boot`.
- **Anti-Bufferbloat & Multi-WAN:** Pre-bundled `sqm-scripts` + `kmod-sched-cake` (CAKE AQM) and `mwan3` + `iptables-nft` (`firewall4`-compatible failover & load balancing), plus DHCP & PPPoE WAN support.
- **Lightweight DNS Security (`set-dns` + `https-dns-proxy`):** One-command DNS-over-HTTPS presets for **NextDNS**, **AdGuard DNS** (public or custom ID), **Cloudflare**, and custom resolvers — zero local adblock RAM bloat. Includes `firewall4` Anti-DNS Leak (`mikrowrt_dns_redirect` forced LAN port 53 DNAT + optional `--block-dot` port 853 REJECT) and `/pool.ntp.org/` `dnsmasq` exceptions to prevent cold-boot RTC/NTP TLS deadlocks.
- **90-Second Dead-Man's Switch Auto-Rollback (`safe-apply` + `mikrowrt-confirm`):** Backs up `/etc/config/` before committing critical changes and automatically restores + reloads `network`, `wireless`, `firewall`, and `sqm` if `mikrowrt-confirm` is not run within 90 seconds.
- **Safe PC Flasher & Interactive Onboarding:** Automated `scripts/flash.ps1` (Windows) & `scripts/flash.sh` (Linux/macOS) with board auto-detection, exact-size MTD backup, double SHA-256 verification, and `< 5 KB` POSIX `ash` setup wizard (`mikrowrt-setup`).

---

## Supported Devices

| Device | Model Code | OpenWrt Profile (`ramips/mt76x8`) | Firmware Size | Partition Limit | SoC / RAM / Flash |
|---|---|---|---|---|---|
| **Xiaomi Mi Router 4C** | `R4CM` | `xiaomi_mi-router-4c` | ~6.7 MB (`6,849 KB`) | `14,976 KB` (~46% used) | MT7628AN / 64 MB / 16 MB SPI NOR |
| **Xiaomi Mi Router 3C** | `R3L` | `xiaomi_miwifi-3c` | ~6.7 MB (`6,849 KB`) | `15,104 KB` (~45% used) | MT7628AN / 64 MB / 16 MB SPI NOR |

> **ABI Guarantee:** OpenWrt 24.10 `ramips/mt76x8` disables kernel FPU emulation (`# CONFIG_MIPS_FP_SUPPORT is not set`). CI compiles and verifies both `mikrowrt-daemon` and `clawdget` via `readelf -A` as `ELF 32-bit LSB, MIPS32r2, Soft float, statically linked`.

---

## Quick Install

### 1. Download & Flash Automatically from PC (From Existing OpenWrt)

Grab the latest images from **[GitHub Releases](https://github.com/iwansagedejambu/mikrowrt/releases)** (or let the flasher download them automatically with `-Latest` / `--latest`):

**Windows (PowerShell):**
```powershell
# Auto-download latest release, detect router model, backup MTD partitions, verify SHA-256, and flash:
.\scripts\flash.ps1 -Latest

# Or flash from local dist\ folder:
.\scripts\flash.ps1
```

**Linux / macOS:**
```sh
sh scripts/flash.sh --latest
# Or from local dist/ folder:
sh scripts/flash.sh
```

> **Safety Flow:** Both flashers verify `/tmp/sysinfo/board_name`, dump byte-exact backups of `u-boot`/`Bootloader` and `factory`/`eeprom` into `backup/<model>-<timestamp>/`, double-check SHA-256 locally and on `/tmp/fw.bin`, and require typing `YES` before running `sysupgrade -n /tmp/fw.bin`.
> For **Stock Xiaomi MiWiFi** (`OpenWRTInvasion` + `mtd -r write /tmp/fw.bin OS1`) or recovery procedures (Failsafe, TFTP, UART, CH341A), see [RECOVERY.md](RECOVERY.md) and [README.id.md](README.id.md).

### 2. Breed Bootloader Flash Offset Warning

> **CRITICAL:** Never flash OpenWrt 24.10 to Breed's default `0x50000` (or `0x40000`) offset — doing so will overwrite the **`factory` WiFi EEPROM & MAC calibration partition**! Always back up **EEPROM** and **Full Flash** in Breed first.

| Router Model | OpenWrt Profile | `firmware` Partition Offset | `factory` EEPROM Offset (DO NOT OVERWRITE) |
|---|---|---|---|
| **Xiaomi Mi Router 3C (R3L)** | `xiaomi_miwifi-3c` | **`0x140000`** (`15,104 KB`) | `0x50000` (`64 KB`) |
| **Xiaomi Mi Router 4C (R4CM)** | `xiaomi_mi-router-4c` | **`0x160000`** (`14,976 KB`) | `0x40000` (`64 KB`) |

### 3. Run the Interactive Setup Wizard on the Router

Wait ~1–2 minutes until the status LED turns solid blue, then SSH in and run `mikrowrt-setup`:

```sh
ssh root@192.168.1.1
mikrowrt-setup
```

Press **Enter** to skip any step:
1. Set `root` SSH password (`passwd`)
2. Configure WAN (`dhcp` or `pppoe`)
3. Configure 2.4 GHz WiFi (`set-wifi`)
4. Configure SQM CAKE anti-bufferbloat (`set-sqm`, with MT7628AN ~40–60 Mbps CPU note)
5. Configure DNS Security (`set-dns`: NextDNS / AdGuard DNS / Cloudflare + optional `--block-dot`)
6. Configure AI Agent API credentials (`chmod 600 /etc/config/mikrowrt`)

Confirm network changes within **90 seconds** to cancel auto-rollback:
```sh
mikrowrt-confirm
```

---

## Daily CLI Tools

| Command | Purpose | Example |
|---|---|---|
| `mikrowrt-ui` | Toggle on-demand LuCI Light (`http://192.168.1.1`) | `mikrowrt-ui on 30` / `mikrowrt-ui off` / `mikrowrt-ui status` |
| `mikrowrt-ai` | AI-assisted config & troubleshooting (mandatory `y/n`) | `mikrowrt-ai "check RAM, WAN, and active SQM"` |
| `mikrowrt-setup` | Interactive onboarding wizard (POSIX `ash`, < 5 KB) | `mikrowrt-setup` |
| `mikrowrt-confirm` | Confirm `safe-apply` changes & cancel 90s rollback | `mikrowrt-confirm` |
| `/usr/libexec/mikrowrt/set-dns` | Configure DoH + Anti-DNS Leak + NTP cold-boot bypass | `/usr/libexec/mikrowrt/set-dns nextdns <ID> --block-dot` |
| `/usr/libexec/mikrowrt/set-sqm` | Configure SQM CAKE (88% kbit/s, overhead 44/18) | `/usr/libexec/mikrowrt/set-sqm 30 10 pppoe` |
| `/usr/libexec/mikrowrt/set-wifi` | Configure 2.4 GHz WPA2 WiFi (country `ID`) | `/usr/libexec/mikrowrt/set-wifi "MyWiFi" "StrongPass123" 6` |
| `/usr/libexec/mikrowrt/diag-net` | Token-efficient diagnostic report (RAM, WAN, DoH, SQM, logs) | `/usr/libexec/mikrowrt/diag-net` |

---

## HTTP API Reference (`mikrowrt-daemon`)

Listens on LAN-only `http://192.168.1.1:8080` by default. Read your auto-generated token with `cat /etc/mikrowrt-token`.

| Endpoint | Auth | Response (`200 OK`) |
|---|---|---|
| `GET /health` | None | `{"status":"ok"}` |
| `GET /metrics` | `Authorization: Bearer <TOKEN>` | `{"mem_total_kb":...,"mem_free_kb":...,"mem_available_kb":...,"interfaces":[{"name":"br-lan","rx_bytes":...,"tx_bytes":...}]}` |
| `GET /status/summary` | `Authorization: Bearer <TOKEN>` | `{"uptime_sec":...,"loadavg":[0.12,0.08,0.05],"mem_total_kb":...,"mem_free_kb":...,"mem_available_kb":...,"dhcp_leases":4}` |

```sh
TOKEN="$(cat /etc/mikrowrt-token)"
curl -s http://192.168.1.1:8080/health
curl -s -H "Authorization: Bearer $TOKEN" http://192.168.1.1:8080/status/summary
```

---

## Screenshots

<!-- Hardware verification screenshots — uncomment after capturing on real Xiaomi Mi Router 4C / 3C hardware:
### 1. Memory Footprint (`free -h` & `diag-net` with LuCI Off)
![MikroWrt free -h and diag-net](docs/screenshots/free-h-diag-net.png)

### 2. On-Demand LuCI Light (`mikrowrt-ui on`)
![MikroWrt LuCI Light Web UI](docs/screenshots/luci-light-ui.png)

### 3. AI-Assisted Configuration (`mikrowrt-ai`)
![MikroWrt AI Assistant](docs/screenshots/mikrowrt-ai-cli.png)
-->

*Real-hardware screenshots (`free -h`, on-demand LuCI Light, and `mikrowrt-ai`) will be added after field testing.*

---

## Building in the Cloud (Zero Local PC Load)

Every push to `main` builds both 4C & 3C images via [`.github/workflows/build.yml`](.github/workflows/build.yml). To publish a versioned GitHub Release automatically:

```sh
git tag v1.0.0
git push origin v1.0.0
# Or via GitHub CLI:
gh workflow run build.yml -f publish_release=true
```

---

## Documentation & License

- **Indonesian Full Guide & Beginner Walkthrough:** [README.id.md](README.id.md)
- **Backup & Disaster Recovery (Failsafe, TFTP, Breed, UART, CH341A):** [RECOVERY.md](RECOVERY.md)
- **Release History:** [CHANGELOG.md](CHANGELOG.md)
- **License:** [MIT License](LICENSE)

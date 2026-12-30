# Changelog

All notable changes to **MikroWrt** will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.0.0] - 2026-12-30

### Added
- **Custom OpenWrt 24.10.x (`ramips/mt76x8`) Firmware** for **Xiaomi Mi Router 4C (`R4CM` / `xiaomi_mi-router-4c`)** and **Xiaomi Mi Router 3C (`R3L` / `xiaomi_miwifi-3c`)** (~6.7 MB `squashfs-sysupgrade.bin`, well within 14,976 KB / 15,104 KB flash limits).
- **Network Performance Stack:** `sqm-scripts` + `kmod-sched-cake` (anti-bufferbloat CAKE AQM), `mwan3` + `iptables-nft` (`firewall4`-compatible multi-WAN failover & load balancing), and `ppp-mod-pppoe` (DHCP + PPPoE WAN), with IPv6 DHCPv6 bloat (`odhcp6c`, `odhcpd-ipv6only`) stripped.
- **Native Rust Monitoring Daemon (`mikrowrt-daemon`):**
  - Zero-dependency pure Rust `std`, statically linked `MIPS32r2` *soft-float* (~515 KB / ≤ 700 KB limit), bounded to 8 concurrent connections, 128 KB worker stack, and `procd` 16 MB virtual memory guard.
  - Constant-time Bearer token auth auto-generated on first boot (`/etc/mikrowrt-token`, `chmod 600`).
  - HTTP API endpoints: `GET /health`, `GET /metrics`, and `GET /status/summary` (uptime, loadavg, RAM, active DHCP leases).
- **AI-Assisted Router Configuration (`mikrowrt-ai` + `clawdget`):**
  - Pure C99 `clawdget` agent statically cross-compiled (`MIPS32r2` *soft-float*, `mbedtls` + HTTP/HTTPS-only `libcurl`) with `ca-bundle` for OpenAI-compatible LLM APIs (DeepSeek, OpenRouter, OpenAI, Gemini).
  - Safety wrapper `/usr/bin/mikrowrt-ai` enforcing mandatory `y/n` confirmation (blocks `-y`/`--auto`), RTC/NTP clock sync check before TLS, tmpfs session storage (`/tmp/mikrowrt-ai`), and MikroWrt guardrailed system prompt (`/etc/mikrowrt/ai-system-prompt.txt`).
- **On-Demand Web UI (`luci-light` + `mikrowrt-ui`):**
  - Includes `luci-light`, `luci-app-sqm`, `luci-app-mwan3`, and `luci-app-https-dns-proxy` (LAN-only HTTP `192.168.1.1:80`, no `luci-ssl`).
  - Disabled and stopped by default on boot (**0 MB RAM overhead** during daily operation); toggled anytime via `mikrowrt-ui on [minutes]` (auto-stop timer), `off`, `status`, `enable-boot`, and `disable-boot`.
- **Lightweight DNS Security (`https-dns-proxy` + `set-dns`):**
  - DNS-over-HTTPS presets for NextDNS, AdGuard DNS (public or custom ID), Cloudflare, and custom DoH resolvers without RAM-heavy local adblock lists.
  - `firewall4` Anti-DNS Leak rules (`mikrowrt_dns_redirect` forced LAN port 53 DNAT + optional `--block-dot` port 853 REJECT) and `/pool.ntp.org/` `dnsmasq` exceptions to prevent cold-boot RTC/NTP TLS deadlocks.
- **Dead-Man's Switch Auto-Rollback (`safe-apply` + `mikrowrt-confirm`):**
  - Backs up `/etc/config/` to `/tmp/mikrowrt-rollback/` and automatically restores and reloads `network`, `wireless`, `firewall`, and `sqm` after 90 seconds unless confirmed with `mikrowrt-confirm`.
- **Validated Helper Scripts & Interactive Onboarding:**
  - `/usr/libexec/mikrowrt/{set-sqm,set-wifi,set-dns,diag-net,safe-apply}` and lightweight POSIX `ash` setup wizard `/usr/bin/mikrowrt-setup` (< 5 KB).
- **Safe PC Flasher Scripts (`scripts/flash.sh` & `scripts/flash.ps1`):**
  - Auto-detects `/tmp/sysinfo/board_name`, performs exact-size MTD backup (`u-boot`/`Bootloader` & `factory`/`eeprom`), double-verifies SHA-256 (local & remote `/tmp/fw.bin`), and requires explicit `YES` confirmation before `sysupgrade -n`.
- **Cloud Build CI & Auto-Releases (`.github/workflows/build.yml`):**
  - Automated OpenWrt 24.10.x official SDK *soft-float* build, POSIX `sh -n` syntax validation, `readelf -A` MIPS32r2 *soft-float* verification, artifact caching, and automatic GitHub Releases on `v*` tags or `publish_release=true`.
- **Documentation & Community Standards:** Bilingual `README.md` (English) & `README.id.md` (Indonesian), `RECOVERY.md`, MIT `LICENSE`, Issue/PR templates, and `CHANGELOG.md`.

# Pi-hole on Proxmox + Xfinity (XB7/XB8) – Full Setup

This repo documents and automates a **Pi-hole** deployment running on:

- **Hypervisor:** Proxmox
- **Guest OS:** Linux Mint
- **Pi-hole VM IP:** `10.0.0.211`
- **Router:** Xfinity XB7 / XB8 (xFi managed, no local admin, no DNS/DHCP controls)

Because modern Xfinity gateways are locked down (no DHCP reservations, no DNS override, no IPv6 disable), this setup is built around:

- A **Linux Mint VM** with a **static IP** set inside the guest
- **Device-level DNS** pointing to Pi-hole (`10.0.0.211`)
- **Pi-hole DHCP disabled**
- **IPv6 disabled inside Pi-hole** to avoid Xfinity DNS bypass

---

## Contents

- `docs/pihole_setup.md`  
  Full, step-by-step reference:
  - Proxmox VM creation
  - Ghostty terminal fixes
  - Static IP with netplan
  - Disabling `systemd-resolved`
  - Pi-hole installation and configuration
  - Xfinity-specific notes and workarounds

- `docs/pihole_cheatsheet.md`  
  One-page “do this” cheat sheet with:
  - Key IPs and hostnames
  - Commands to run
  - Blocklist URLs
  - Pi-hole UI settings
  - Per-device DNS settings

- `scripts/pihole_autosetup.sh`  
  Bash script that:
  - Sets the static IP on `enp6s18` → `10.0.0.211/24`
  - Sets hostname to `pihole`
  - Disables `systemd-resolved`
  - Installs Pi-hole
  - Configures Cloudflare as upstream
  - Disables Pi-hole DHCP
  - Adds the recommended blocklists
  - Runs `pihole updateGravity`

---

## Quick Start

### 1. Clone the repo

```bash
git clone https://github.com/<your-username>/pihole-proxmox-xfinity.git
cd pihole-proxmox-xfinity

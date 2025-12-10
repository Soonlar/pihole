# Pi-hole Setup Reference Guide
### Linux Mint VM on Proxmox + Xfinity XB7/XB8 (2025)

This repo documents a complete, working Pi-hole setup running on:

- **Hypervisor:** Proxmox
- **Guest OS:** Linux Mint
- **Pi-hole VM IP:** `10.0.0.211`
- **Router:** Xfinity XB7 / XB8 (xFi Managed, no local admin, no DNS/DHCP reservations)

Xfinity’s locked‑down gateway forces some non‑standard choices. This guide is tuned specifically for that environment.

---

## 1. Architecture Overview

- Pi-hole runs in a **Linux Mint VM** on Proxmox.
- The VM has a **static IP: `10.0.0.211`** configured in the guest (netplan).
- Xfinity **does NOT** allow:
  - Router DNS changes
  - DHCP reservations
  - Disabling IPv6
  - Access to `http://10.0.0.1` admin
- Because of that:
  - **Pi-hole DHCP is OFF.**
  - **DNS is set per-device** (PCs, phones, etc.) to `10.0.0.211`.
  - **IPv6 is disabled in Pi-hole** so Xfinity can’t bypass over v6.
- Proxmox “hostname” of the VM: `pihole` (for clarity in the UI).
- Linux hostname inside the VM: `pihole`.

---

## 2. Proxmox VM Setup (Linux Mint Guest)

Basic VM parameters (tune as you like):

- Name: `pihole`
- Cores: 1–2
- RAM: 1–2 GB
- Disk: 8–16 GB
- Network: VirtIO NIC (`enp6s18` in this environment)

Install Linux Mint normally inside the VM.

### Enable QEMU Guest Agent in the VM

```bash
sudo apt update
sudo apt install -y qemu-guest-agent
sudo systemctl enable --now qemu-guest-agent
```

Then in **Proxmox UI**:

- VM → **Options** → **QEMU Guest Agent** → `Enabled`

This improves shutdowns, IP reporting, and general integration.

---

## 3. Ghostty Terminal Fix (Client Side)

On the Mac using **Ghostty**, the terminal type is `xterm-ghostty`, which Mint doesn’t know. That breaks `nano`, dialog-based installers, etc., with:

> Error opening terminal: xterm-ghostty.

Fix it in each SSH session with:

```bash
export TERM=xterm-256color
```

If that fails:

```bash
export TERM=xterm
```

To make it persistent in your user shell on Mint:

```bash
nano ~/.bashrc
```

Add:

```bash
export TERM=xterm-256color
```

Then reload:

```bash
source ~/.bashrc
```

Any time a weird terminal error pops up again, remember: `export TERM=xterm-256color`.

---

## 4. Static IP Config in Linux Mint (Netplan)

Pi-hole **must** live at a fixed IP. Xfinity **cannot** reserve IPs, so the VM sets its own static IP.

- Interface: `enp6s18`
- IP: `10.0.0.211/24`
- Gateway: `10.0.0.1`

Create netplan config:

```bash
sudo nano /etc/netplan/01-static.yaml
```

Paste this **exact** content:

```yaml
network:
  version: 2
  renderer: NetworkManager
  ethernets:
    enp6s18:
      dhcp4: no
      addresses:
        - 10.0.0.211/24
      routes:
        - to: default
          via: 10.0.0.1
      nameservers:
        addresses:
          - 127.0.0.1
          - 1.1.1.1
```

Fix permissions (netplan complains if too open):

```bash
sudo chmod 600 /etc/netplan/01-static.yaml
```

Apply:

```bash
sudo netplan apply
```

Verify:

```bash
ip a
```

Expected:

```text
2: enp6s18: ...
    inet 10.0.0.211/24 brd 10.0.0.255 scope global enp6s18
       valid_lft forever preferred_lft forever
```

Critically: **no `dynamic` flag** — that means the IP is truly static.

---

## 5. Set Hostname to `pihole`

Set system hostname:

```bash
sudo hostnamectl set-hostname pihole
```

Update `/etc/hosts`:

```bash
sudo nano /etc/hosts
```

Change the line like:

```text
127.0.1.1 VM-LinuxMint
```

to:

```text
127.0.1.1 pihole
```

Reboot:

```bash
sudo reboot
```

After reboot:

```bash
hostname
```

Should show:

```text
pihole
```

This rename does **not** break Pi-hole or networking.

---

## 6. Disable systemd-resolved and Point DNS to Pi-hole

Mint’s `systemd-resolved` can compete for port 53. Pi-hole must own port 53.

Disable it:

```bash
sudo systemctl disable --now systemd-resolved
```

Fix `/etc/resolv.conf` to point to local Pi-hole:

```bash
sudo rm -f /etc/resolv.conf
echo "nameserver 127.0.0.1" | sudo tee /etc/resolv.conf
```

This ensures the **VM itself** uses Pi-hole for DNS once Pi-hole is running.

---

## 7. Install Pi-hole

Update packages:

```bash
sudo apt update && sudo apt upgrade -y
```

Install curl if missing:

```bash
sudo apt install -y curl
```

Run installer (interactive):

```bash
curl -sSL https://install.pi-hole.net | bash
```

If you see `Error opening terminal: xterm-ghostty`, fix with:

```bash
export TERM=xterm-256color
```

then re-run the installer.

### Recommended choices in installer

- Upstream DNS: **Cloudflare (1.1.1.1)**
- Web admin: **Yes**
- Web server: **Yes (lighttpd)**
- Logging: **Yes**
- Privacy: your preference (Level 0 for full visibility)

### Set admin password (Pi-hole v6)

```bash
pihole setpassword
```

Then access the admin UI from any device that can reach the VM:

```text
http://10.0.0.211/admin
```

---

## 8. Xfinity Gateway Realities (XB7/XB8, xFi)

With recent firmware & xFi Complete, your gateway:

- Blocks `http://10.0.0.1` and shows a “use the app” message.
- Hides or removes:
  - DHCP reservations
  - DNS server configuration
  - IPv6 disable switch
- Forces managed mode: you **cannot** make it hand out Pi-hole as DNS.

Because of that:

- **Pi-hole DHCP server must be OFF.**
- **DNS must be set per device** (see next section).
- **IPv6 must be disabled in Pi-hole** to avoid leaks.

There is no magic router-side fix short of putting the gateway into **bridge mode** and using your own router.

---

## 9. Device-Level DNS (Required Strategy)

You point specific devices to Pi-hole:

### DNS to use on all devices:

```text
10.0.0.211
```

#### iOS (iPhone / iPad)

- Settings → Wi-Fi → tap `(i)` on your network  
- **Configure DNS** → Manual  
- Delete existing entries, add:

  ```text
  10.0.0.211
  ```

#### Windows 10/11

- Control Panel → Network and Internet → Network Connections  
- Right-click adapter → Properties  
- Select **Internet Protocol Version 4 (TCP/IPv4)** → Properties  
- Use the following DNS servers:

  ```text
  Preferred DNS: 10.0.0.211
  Alternate DNS: (blank)
  ```

#### macOS

- System Settings → Network → Wi-Fi/Ethernet → Details  
- DNS → add:

  ```text
  10.0.0.211
  ```

#### Android (varies by device)

- Wi-Fi → your network → Advanced / IP Settings → Static  
- DNS 1:

  ```text
  10.0.0.211
  ```

This is how you “route” traffic through Pi-hole in your Xfinity environment.

---

## 10. Pi-hole Core Configuration

All configuration is via `http://10.0.0.211/admin` unless otherwise stated.

### 10.1 Disable Pi-hole DHCP

- **Settings → DHCP**
- Ensure **DHCP server** is **OFF**.

Xfinity’s gateway stays the DHCP server.

### 10.2 DNS Settings

**Settings → DNS**:

- Enable:
  - ✅ Cloudflare (1.1.1.1 / 1.0.0.1)
  - ✅ (Optional) DNSSEC
- Disable:
  - ❌ All IPv6-related DNS boxes
  - ❌ Other upstreams like Google, OpenDNS, unless explicitly desired

### 10.3 Conditional Forwarding (Nice to Have)

**Settings → DNS → Conditional Forwarding**:

```text
Local network: 10.0.0.0/24
IP of your router (gateway): 10.0.0.1
Local domain name: lan
```

This helps Pi-hole resolve client IPs to names in the query log.

### 10.4 Privacy Level

**Settings → Privacy**:

- Level 0 = full detail (good for home + debugging)
- Level 3 = more anonymous

Choose based on taste; it does not break functionality.

---

## 11. Blocklists (Recommended Set)

Pi-hole v6 renamed **Adlists** to **Lists**.

Go to:

- Left sidebar: **Lists**
- Choose **Blocklists**
- Click **Add Blocklist** for each entry below.

### 11.1 StevenBlack Unified Hosts (Core List)

```text
https://raw.githubusercontent.com/StevenBlack/hosts/master/hosts
```

### 11.2 AdGuard DNS Filter (Clean, Strong)

```text
https://v.firebog.net/hosts/AdguardDNS.txt
```

### 11.3 1Hosts Lite (Correct, Current URL)

```text
https://raw.githubusercontent.com/badmojr/1Hosts/master/Lite/domains.txt
```

After adding lists, update gravity:

```bash
pihole updateGravity
```

**Do NOT** add 20+ random lists; this 3‑list combo is strong, fast, and stable.

---

## 12. Verifying Pi-hole Operation

### 12.1 From a device that uses Pi-hole DNS

```bash
nslookup google.com
```

Expected:

```text
Server:  10.0.0.211
```

### 12.2 Test ad blocking

Visit:

- `https://doubleclick.net`
- `https://ads.google.com`

These should fail to load or be blocked.

### 12.3 Query Log

Go to:

```text
http://10.0.0.211/admin
```

Left sidebar → **Query Log**  
You should see live DNS requests from devices using `10.0.0.211` as DNS.

---

## 13. Pi-hole Service Notes

Pi-hole does **not** require you to log in to be “active.”

- The DNS service (`pihole-FTL`) starts at boot.
- Any device configured to use `10.0.0.211` will send DNS queries to Pi-hole automatically.

Check service status:

```bash
sudo systemctl status pihole-FTL
```

If it’s `active (running)`, Pi-hole is live.

---

## 14. Automation Script

See `pihole_autosetup.sh` in this repo for an end‑to‑end automation script that:

- Sets static IP via netplan
- Disables `systemd-resolved`
- Installs Pi-hole
- Configures upstream DNS
- Disables DHCP in Pi-hole
- Installs the recommended blocklists
- Updates gravity

You still need to:
- Set per‑device DNS to `10.0.0.211`
- Set your Pi-hole web password (`pihole setpassword`)
- Accept prompts in the interactive installer

---

## 15. Future Improvements

- Add Unbound for local recursive DNS
- Move Xfinity gateway to bridge mode and run your own router
- Add per‑client groups / different blocklists
- Add backup/restore scripts for `/etc/pihole`

For now, this guide describes a **stable, production‑worthy home Pi-hole setup** given Xfinity’s restrictions.

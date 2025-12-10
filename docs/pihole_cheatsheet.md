# Pi-hole One-Page Cheat Sheet
### Linux Mint VM on Proxmox + Xfinity

---

## IPs & Names

- Pi-hole VM IP: **`10.0.0.211`**
- Gateway (router): **`10.0.0.1`**
- VM NIC: **`enp6s18`**
- Hostname (VM): **`pihole`**

---

## Ghostty Terminal Fix (before using `nano`, installer, etc.)

```bash
export TERM=xterm-256color
```

(If that fails: `export TERM=xterm`)

Persistent:

```bash
echo 'export TERM=xterm-256color' >> ~/.bashrc
source ~/.bashrc
```

---

## Static IP (Netplan)

```bash
sudo nano /etc/netplan/01-static.yaml
```

Paste:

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

Apply:

```bash
sudo chmod 600 /etc/netplan/01-static.yaml
sudo netplan apply
ip a   # confirm 10.0.0.211 with no 'dynamic'
```

---

## Disable systemd-resolved

```bash
sudo systemctl disable --now systemd-resolved
sudo rm -f /etc/resolv.conf
echo "nameserver 127.0.0.1" | sudo tee /etc/resolv.conf
```

---

## Install Pi-hole

```bash
sudo apt update && sudo apt upgrade -y
sudo apt install -y curl
curl -sSL https://install.pi-hole.net | bash
```

After install:

```bash
pihole setpassword
```

Dashboard:

```text
http://10.0.0.211/admin
```

---

## Pi-hole Core Settings (UI)

- **DHCP:** OFF  
  - Settings → DHCP → uncheck DHCP server

- **DNS (Settings → DNS):**
  - ON: Cloudflare (1.1.1.1 / 1.0.0.1)
  - OFF: all IPv6 DNS, Google, OpenDNS, etc.

- **Conditional Forwarding (optional):**
  - Network: `10.0.0.0/24`
  - Gateway: `10.0.0.1`
  - Domain: `lan`

---

## Blocklists (Lists → Blocklists → Add Blocklist)

```text
https://raw.githubusercontent.com/StevenBlack/hosts/master/hosts
https://v.firebog.net/hosts/AdguardDNS.txt
https://raw.githubusercontent.com/badmojr/1Hosts/master/Lite/domains.txt
```

Apply:

```bash
pihole updateGravity
```

---

## Per-Device DNS (Xfinity)

Set DNS to **`10.0.0.211`** on:

- iOS: Wi‑Fi → (i) → Configure DNS → Manual  
- Windows: IPv4 DNS settings  
- macOS: Network → DNS → add `10.0.0.211`  
- Android: Wi‑Fi → IP Settings → Static → DNS1

---

## Quick Tests

Check DNS server:

```bash
nslookup google.com
```

Expected server: `10.0.0.211`.

Query log:

```text
http://10.0.0.211/admin → Query Log
```

Check service:

```bash
sudo systemctl status pihole-FTL
```

If `active (running)`, Pi-hole is live.

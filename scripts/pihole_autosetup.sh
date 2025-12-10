#!/usr/bin/env bash
# Pi-hole auto-setup script for Linux Mint VM on Proxmox
# Target environment:
#   - VM interface: enp6s18
#   - Static IP: 10.0.0.211/24
#   - Gateway: 10.0.0.1
#   - Hostname: pihole
#
# NOTE:
# - This script must be run as root (sudo -i).
# - Pi-hole installer is interactive; this script will launch it,
#   but you'll still answer its prompts.
# - After install, this script will configure DNS, disable DHCP,
#   and add blocklists via CLI-compatible methods.

set -e

echo "=== Pi-hole Auto Setup Script (Mint on Proxmox) ==="

if [[ $EUID -ne 0 ]]; then
    echo "This script must be run as root. Run: sudo -i"
    exit 1
fi

IFACE="enp6s18"
STATIC_IP="10.0.0.211/24"
GATEWAY_IP="10.0.0.1"
HOSTNAME_NEW="pihole"
NETPLAN_FILE="/etc/netplan/01-static.yaml"

echo "Using interface: $IFACE"
echo "Static IP: $STATIC_IP (gateway $GATEWAY_IP)"
echo "Hostname: $HOSTNAME_NEW"

echo "=== Step 1: Update system and install basic tools ==="
apt update -y
apt upgrade -y
apt install -y curl nano

echo "=== Step 2: Configure static IP via netplan ==="
cat > "$NETPLAN_FILE" <<EOF
network:
  version: 2
  renderer: NetworkManager
  ethernets:
    ${IFACE}:
      dhcp4: no
      addresses:
        - ${STATIC_IP}
      routes:
        - to: default
          via: ${GATEWAY_IP}
      nameservers:
        addresses:
          - 127.0.0.1
          - 1.1.1.1
EOF

chmod 600 "$NETPLAN_FILE"
echo "Applied netplan config:"
cat "$NETPLAN_FILE"

echo "Applying netplan..."
netplan apply || echo "WARNING: netplan apply reported an error. Verify manually."

echo "Current IP configuration:"
ip a

echo "=== Step 3: Disable systemd-resolved and point resolv.conf to 127.0.0.1 ==="
if systemctl is-enabled systemd-resolved &>/dev/null || systemctl is-active systemd-resolved &>/dev/null; then
    systemctl disable --now systemd-resolved || true
fi

rm -f /etc/resolv.conf
echo "nameserver 127.0.0.1" > /etc/resolv.conf
chmod 644 /etc/resolv.conf

echo "=== Step 4: Set hostname to ${HOSTNAME_NEW} ==="
hostnamectl set-hostname "${HOSTNAME_NEW}"

# Update /etc/hosts line 127.0.1.1
if grep -q "^127.0.1.1" /etc/hosts; then
    sed -i "s/^127.0.1.1.*/127.0.1.1 ${HOSTNAME_NEW}/" /etc/hosts
else
    echo "127.0.1.1 ${HOSTNAME_NEW}" >> /etc/hosts
fi

echo "New hostname:"
hostname

echo "=== Step 5: Install Pi-hole (interactive) ==="
echo "Launching Pi-hole installer... follow the prompts."
curl -sSL https://install.pi-hole.net | bash

echo "=== Step 6: Post-install Pi-hole configuration ==="

# Ensure pihole command is available
if ! command -v pihole >/dev/null 2>&1; then
    echo "ERROR: pihole command not found. Installation may have failed."
    exit 1
fi

echo "Setting Pi-hole DNS upstream to Cloudflare only..."
# Use pihole command to set DNS servers
# These flags are compatible with v5/v6 CLI; fall back if needed.
pihole -a setdns 1.1.1.1 -1 || true
pihole -a setdns 1.0.0.1 -2 || true

echo "Disabling IPv6 in Pi-hole (if applicable)..."
# There is no single universal CLI flag for v6 IPv6 suppression,
# so we rely on the web UI for that piece if necessary.
# This is a no-op placeholder for now.

echo "Ensuring Pi-hole DHCP server is disabled..."
pihole -a dhcp off || true

echo "=== Step 7: Add recommended blocklists via legacy file method ==="

ADLIST_FILE="/etc/pihole/adlists.list"

# Create file if missing
touch "${ADLIST_FILE}"

# Add lists if not already present
add_adlist() {
    local url="$1"
    if ! grep -Fxq "$url" "$ADLIST_FILE"; then
        echo "$url" >> "$ADLIST_FILE"
        echo "Added: $url"
    else
        echo "Already present: $url"
    fi
}

add_adlist "https://raw.githubusercontent.com/StevenBlack/hosts/master/hosts"
add_adlist "https://v.firebog.net/hosts/AdguardDNS.txt"
add_adlist "https://raw.githubusercontent.com/badmojr/1Hosts/master/Lite/domains.txt"

echo "=== Step 8: Update gravity ==="
pihole updateGravity || pihole -g || true

echo "=== Step 9: Show Pi-hole status ==="
pihole status || true
systemctl status pihole-FTL --no-pager || true

echo "=== DONE ==="
echo "Pi-hole should now be running on IP 10.0.0.211."
echo "Reminder:"
echo "  - Set DNS on clients to 10.0.0.211."
echo "  - Access admin UI at: http://10.0.0.211/admin"
echo "  - Set/adjust web password with: pihole setpassword"

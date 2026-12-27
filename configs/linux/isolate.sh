#!/bin/bash
# Prepares the target for the isolated lab network. Run with sudo, then on the Proxmox host:
#   qm shutdown 102 && qm set 102 --delete net0,ipconfig0 && qm start 102
set -euo pipefail
IP=10.10.10.30/24
DEV=$(ip -o -4 addr show | awk -v ip="$IP" '$4 == ip {print $2}')
[ -n "$DEV" ] || { echo "no interface has $IP"; exit 1; }
MAC=$(cat "/sys/class/net/$DEV/address")

# Stop cloud-init from rewriting the network or repeating first-boot steps
touch /etc/cloud/cloud-init.disabled
rm -f /etc/netplan/50-cloud-init.yaml

# The login banner scripts run dozens of commands per login, and each one is an audit alert
chmod -x /etc/update-motd.d/*

# Lab NIC only: no gateway and no DNS, so there's no way out
cat > /etc/netplan/60-lab.yaml <<YAML
network:
  version: 2
  ethernets:
    lab0:
      match:
        macaddress: "$MAC"
      set-name: lab0
      dhcp4: false
      dhcp6: false
      accept-ra: false
      addresses: [$IP]
YAML
chmod 600 /etc/netplan/60-lab.yaml
netplan generate
echo "ready: $DEV ($MAC) becomes lab0 at $IP on next boot"

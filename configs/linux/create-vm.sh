#!/bin/sh
# Creates the target VM (ID 102) on the Proxmox host from the Ubuntu 24.04 cloud image.
# Run as root on the Proxmox host. Needs:
#   - /root/homelab_ed25519.pub (the Mac's lab SSH key)
#   - cloud-init-vendor.yaml copied to /var/lib/vz/snippets/target-vendor.yaml
# net0 (home network, DHCP) is only for installing packages. isolate.sh and
# "qm set 102 --delete net0" remove it afterwards.
set -e
IMG=/mnt/pve/hdd/cloud-images/noble-server-cloudimg-amd64.img
BASE=https://cloud-images.ubuntu.com/noble/current

# Fetch the cloud image unless the current one is already here, and verify it
mkdir -p "$(dirname "$IMG")" && cd "$(dirname "$IMG")"
wget -q -O SHA256SUMS "$BASE/SHA256SUMS"
grep " \*$(basename "$IMG")\$" SHA256SUMS > image.sha256
if ! sha256sum -c --status image.sha256 2>/dev/null; then
  wget -q -O "$(basename "$IMG")" "$BASE/$(basename "$IMG")"
fi
sha256sum -c image.sha256

qm create 102 --name target --ostype l26 --machine q35 --cpu host --cores 1 --memory 1024 --balloon 0 \
  --scsihw virtio-scsi-single --agent enabled=1 \
  --net0 virtio,bridge=vmbr0 --net1 virtio,bridge=vmbr1 \
  --serial0 socket --vga std --onboot 0
qm set 102 --scsi0 "local-lvm:0,import-from=$IMG,discard=on,ssd=1,iothread=1"
qm resize 102 scsi0 20G
qm set 102 --ide2 local-lvm:cloudinit --boot order=scsi0 \
  --ciuser seb --sshkeys /root/homelab_ed25519.pub \
  --ipconfig0 ip=dhcp --ipconfig1 ip=10.10.10.30/24 \
  --nameserver 1.1.1.1 --searchdomain lab.local \
  --cicustom vendor=local:snippets/target-vendor.yaml
qm start 102

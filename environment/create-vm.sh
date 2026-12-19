#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
state="$PWD/.state"
name=iot-evaluation
uri=qemu:///session
for tool in virsh qemu-img genisoimage curl ssh-keygen python3; do
  command -v "$tool" >/dev/null || { echo "Missing host tool: $tool" >&2; exit 1; }
done
[[ -r /dev/kvm && -w /dev/kvm ]] || { echo 'KVM device access is required.' >&2; exit 1; }
grep -Eq '(^| )(vmx|svm)( |$)' /proc/cpuinfo || { echo 'Hardware virtualization unavailable.' >&2; exit 1; }
nested=$(cat /sys/module/kvm_intel/parameters/nested 2>/dev/null || cat /sys/module/kvm_amd/parameters/nested)
[[ $nested == Y || $nested == 1 ]] || { echo 'Enable nested KVM on the physical machine.' >&2; exit 1; }

mkdir -p "$state"
chmod 700 "$state"
if virsh -c "$uri" dominfo "$name" >/dev/null 2>&1; then
  if [[ $(virsh -c "$uri" domstate "$name") != running ]]; then
    virsh -c "$uri" start "$name"
  fi
else
  if [[ ! -f "$state/debian.qcow2" ]]; then
    base=https://cloud.debian.org/images/cloud/trixie/latest
    image=debian-13-genericcloud-amd64.qcow2
    curl -fLsS --retry 5 "$base/$image" -o "$state/$image.part"
    curl -fsSL --retry 5 "$base/SHA512SUMS" -o "$state/SHA512SUMS"
    checksum=$(awk -v image="$image" '$2 == image || $2 == "*" image {print $1}' "$state/SHA512SUMS")
    printf '%s  %s\n' "$checksum" "$state/$image.part" | sha512sum --check
    mv "$state/$image.part" "$state/debian.qcow2"
    qemu-img resize "$state/debian.qcow2" 50G
  fi
  if [[ ! -f "$state/id_ed25519" ]]; then
    ssh-keygen -q -t ed25519 -N '' -f "$state/id_ed25519"
  fi
  cat > "$state/user-data" <<CLOUD
#cloud-config
hostname: iot-evaluation
users:
  - name: iot
    groups: [sudo]
    shell: /bin/bash
    sudo: ALL=(ALL) NOPASSWD:ALL
    ssh_authorized_keys:
      - $(cat "$state/id_ed25519.pub")
package_update: true
packages:
  - qemu-system-x86
  - linux-image-amd64
  - libvirt-daemon-system
  - libvirt-clients
  - vagrant
  - vagrant-libvirt
  - git
  - curl
  - openssh-server
  - jq
  - rsync
runcmd:
  - [systemctl, enable, --now, libvirtd]
  - [usermod, -aG, "libvirt,kvm", iot]
CLOUD
  printf 'instance-id: iot-evaluation\nlocal-hostname: iot-evaluation\n' > "$state/meta-data"
  genisoimage -quiet -output "$state/seed.iso" -volid cidata -joliet -rock "$state/user-data" "$state/meta-data"
  python3 - "$state" > "$state/domain.xml" <<'PY'
import sys
from xml.sax.saxutils import escape
path = escape(sys.argv[1])
print(f"""<domain type='kvm' xmlns:qemu='http://libvirt.org/schemas/domain/qemu/1.0'>
  <name>iot-evaluation</name>
  <memory unit='MiB'>14336</memory>
  <vcpu>6</vcpu>
  <os firmware='efi'><type arch='x86_64' machine='q35'>hvm</type><firmware><feature enabled='no' name='secure-boot'/></firmware></os>
  <features><acpi/><apic/></features>
  <cpu mode='host-passthrough' check='none'/>
  <devices>
    <disk type='file' device='disk'>
      <driver name='qemu' type='qcow2'/>
      <source file='{path}/debian.qcow2'/>
      <target dev='vda' bus='virtio'/>
    </disk>
    <disk type='file' device='cdrom'>
      <driver name='qemu' type='raw'/>
      <source file='{path}/seed.iso'/>
      <target dev='sda' bus='sata'/>
      <readonly/>
    </disk>
    <console type='pty'/>
  </devices>
  <qemu:commandline>
    <qemu:arg value='-netdev'/>
    <qemu:arg value='user,id=iotnet,hostfwd=tcp:127.0.0.1:2222-:22'/>
    <qemu:arg value='-device'/>
    <qemu:arg value='virtio-net-pci,netdev=iotnet,bus=pcie.0,addr=0x10'/>
  </qemu:commandline>
</domain>""")
PY
  virsh -c "$uri" define "$state/domain.xml"
  virsh -c "$uri" start "$name"
fi
echo "Connect using: ssh -i $state/id_ed25519 -p 2222 iot@127.0.0.1"

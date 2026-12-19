#!/usr/bin/env bash
set -euo pipefail
# AlmaLinux 10 uses NetworkManager keyfiles; configure only the dedicated NIC.
vm_hostname=$1
private_ip=$2
printf '%s\n' "$vm_hostname" > /etc/hostname
hostname "$vm_hostname"
management_iface=$(ip -4 route show default | awk '{print $5; exit}')
: "${management_iface:?Management network interface missing}"
if nmcli connection show iot-private >/dev/null 2>&1; then
  private_iface=$(nmcli -g connection.interface-name connection show iot-private)
else
  private_iface=$(nmcli -t -f DEVICE,TYPE device status | awk -F: -v mgmt="$management_iface" '$2 == "ethernet" && $1 != mgmt {print $1; exit}')
  : "${private_iface:?Private network interface missing}"
  nmcli connection add type ethernet ifname "$private_iface" con-name iot-private
fi
nmcli connection modify iot-private connection.interface-name "$private_iface" connection.autoconnect yes connection.autoconnect-priority 100 ipv4.method manual ipv4.addresses "$private_ip/24" ipv4.never-default yes ipv6.method disabled
nmcli connection up iot-private
dnf install -y curl iproute iptables-nft kernel-modules kernel-modules-extra
printf 'overlay\nbr_netfilter\n' > /etc/modules-load.d/iot-k3s.conf

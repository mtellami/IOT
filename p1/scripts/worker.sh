#!/usr/bin/env bash
set -euo pipefail
export PATH="/usr/local/bin:$PATH"
: "${IOT_TOKEN:?Missing cluster token}"
modprobe overlay
modprobe br_netfilter
# Vagrant private networks isolate this lab from external traffic.
systemctl disable --now firewalld 2>/dev/null || true
install -d -m 0700 /etc/rancher/k3s
install -m 0644 /tmp/iot-k3s.yaml /etc/rancher/k3s/config.yaml
ip_address=$(awk '/^node-ip:/ {print $2}' /etc/rancher/k3s/config.yaml)
iface=$(ip -o -4 addr show | awk -v ip="$ip_address" 'index($4, ip "/") == 1 {print $2; exit}')
: "${iface:?Private network interface missing}"
install -m 0600 /dev/null /etc/rancher/k3s/iot-token
printf '%s\n' "$IOT_TOKEN" > /etc/rancher/k3s/iot-token
printf 'flannel-iface: "%s"\ntoken-file: /etc/rancher/k3s/iot-token\n' "$iface" >> /etc/rancher/k3s/config.yaml
timeout 900 bash -c 'until curl -ksSf --connect-timeout 3 https://192.168.56.110:6443/cacerts >/dev/null; do sleep 5; done'
curl -fsSL --retry 5 https://get.k3s.io -o /tmp/install-k3s.sh
timeout 900 env INSTALL_K3S_FORCE_RESTART=true INSTALL_K3S_VERSION=v1.36.8+k3s1 INSTALL_K3S_EXEC=agent sh /tmp/install-k3s.sh
systemctl is-active k3s-agent

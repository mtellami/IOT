#!/usr/bin/env bash
set -euo pipefail

dnf install -y curl

TOKEN="$1"

curl -sfL https://get.k3s.io | \
  INSTALL_K3S_EXEC="server --node-ip=192.168.56.110" \
  K3S_TOKEN="$TOKEN" sh -

mkdir -p /home/vagrant/.kube
cp /etc/rancher/k3s/k3s.yaml /home/vagrant/.kube/config
chown -R vagrant:vagrant /home/vagrant/.kube

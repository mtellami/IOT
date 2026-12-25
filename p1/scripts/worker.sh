#!/usr/bin/env bash
set -euo pipefail

dnf install -y curl

TOKEN="$1"

for i in $(seq 1 60); do
  if curl -sk https://192.168.56.110:6443 >/dev/null 2>&1; then
    break
  fi
  sleep 5
done

curl -sfL https://get.k3s.io | \
  INSTALL_K3S_EXEC="agent --node-ip=192.168.56.111" \
  K3S_URL="https://192.168.56.110:6443" \
  K3S_TOKEN="$TOKEN" sh -

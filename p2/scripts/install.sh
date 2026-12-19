#!/usr/bin/env bash
set -euo pipefail
export PATH="/usr/local/bin:$PATH"
modprobe overlay
modprobe br_netfilter
systemctl disable --now firewalld 2>/dev/null || true
install -d -m 0755 /etc/rancher/k3s
install -m 0644 /tmp/iot-confs/k3s.yaml /etc/rancher/k3s/config.yaml
iface=$(ip -o -4 addr show | awk '$4 ~ /^192\.168\.56\.110\// {print $2; exit}')
: "${iface:?Private network interface missing}"
printf 'flannel-iface: "%s"\n' "$iface" >> /etc/rancher/k3s/config.yaml
curl -fsSL --retry 5 https://get.k3s.io -o /tmp/install-k3s.sh
timeout 900 env INSTALL_K3S_FORCE_RESTART=true INSTALL_K3S_VERSION=v1.36.8+k3s1 INSTALL_K3S_EXEC=server sh /tmp/install-k3s.sh
timeout 300 bash -c 'until kubectl get --raw=/readyz >/dev/null 2>&1; do sleep 5; done'
kubectl apply -f /tmp/iot-confs/apps.yaml -f /tmp/iot-confs/services.yaml -f /tmp/iot-confs/ingress.yaml
for app in app1 app2 app3; do
  kubectl rollout status deployment/"$app" --timeout=300s
done
timeout 300 bash -c 'until kubectl -n kube-system get deployment traefik >/dev/null 2>&1; do sleep 5; done'
kubectl -n kube-system rollout status deployment/traefik --timeout=300s

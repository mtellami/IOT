#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
vagrant ssh mtellamiS -c 'hostname; ip -4 a; timeout 300 bash -c "until systemctl is-active --quiet k3s; do sleep 5; done" && systemctl is-active k3s'
vagrant ssh mtellamiSW -c 'hostname; ip -4 a; timeout 300 bash -c "until systemctl is-active --quiet k3s-agent; do sleep 5; done" && systemctl is-active k3s-agent'
vagrant ssh mtellamiS -c 'timeout 300 bash -c "until kubectl get --raw=/readyz >/dev/null 2>&1; do sleep 5; done" && kubectl wait --for=condition=Ready node/mtellamis node/mtellamisw --timeout=300s && kubectl get nodes -o wide'
vagrant ssh mtellamiS -c 'test "$(kubectl get node mtellamis -o jsonpath="{.status.addresses[?(@.type==\"InternalIP\")].address}")" = 192.168.56.110 && test "$(kubectl get node mtellamisw -o jsonpath="{.status.addresses[?(@.type==\"InternalIP\")].address}")" = 192.168.56.111'

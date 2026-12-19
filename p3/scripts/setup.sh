#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/common.sh"
CLUSTER=iot-p3
bootstrap "$P3_DIR/confs/cluster.yaml" iot-bonus
k apply -f "$P3_DIR/confs/argocd/application.yaml"
echo 'Argo CD dashboard: kubectl --context k3d-iot-p3 -n argocd port-forward svc/argocd-server 8080:443'

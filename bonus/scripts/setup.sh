#!/usr/bin/env bash
set -euo pipefail
BONUS_DIR=$(cd "$(dirname "$0")/.." && pwd)
source "$BONUS_DIR/../p3/scripts/common.sh"
CLUSTER=iot-bonus
bootstrap "$BONUS_DIR/confs/cluster.yaml" iot-p3
k create namespace gitlab --dry-run=client -o yaml | k apply -f -
k apply -f "$BONUS_DIR/confs/gitlab"
k -n kube-system rollout restart deployment/coredns
k -n kube-system rollout status deployment/coredns --timeout=180s
if ! getent hosts gitlab.iot.test | grep -q '^127\.0\.0\.1 '; then
  if getent hosts gitlab.iot.test >/dev/null; then
    echo 'Correct the existing gitlab.iot.test entry to 127.0.0.1 in /etc/hosts.' >&2
    exit 1
  fi
  echo '127.0.0.1 gitlab.iot.test' | sudo tee -a /etc/hosts >/dev/null
fi
k -n gitlab rollout status statefulset/gitlab --timeout=3600s
"$BONUS_DIR/scripts/init-gitlab.sh"
k apply -f "$BONUS_DIR/confs/argocd/application.yaml"

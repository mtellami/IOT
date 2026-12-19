#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/../../p3/scripts/common.sh"
CLUSTER=iot-bonus
k -n gitlab rollout status statefulset/gitlab --timeout=1800s
k -n argocd rollout status deployment/argocd-repo-server --timeout=300s
k -n gitlab get pods,pvc,svc
curl -fsS --retry 12 --retry-all-errors --retry-delay 5 http://gitlab.iot.test:8081/help >/dev/null
k -n argocd exec deployment/argocd-repo-server -- git ls-remote http://gitlab.iot.test:8081/root/mtellami-iot-gitops.git refs/heads/main
verify_playground "${1:-v1}"

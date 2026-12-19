#!/usr/bin/env bash
# Shared by the mandatory and bonus K3d environments.
P3_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
source "$P3_DIR/scripts/versions.sh"

k() { kubectl --context "k3d-$CLUSTER" "$@"; }

bootstrap() {
  local config=$1 other=$2
  for tool in docker k3d kubectl curl jq git; do
    command -v "$tool" >/dev/null || { echo "Install $tool with install-tools.sh." >&2; return 1; }
  done
  docker info >/dev/null || { echo 'Docker must be running and accessible.' >&2; return 1; }
  if k3d cluster list -o json | jq -e --arg name "$other" '.[] | select(.name == $name)' >/dev/null; then
    k3d cluster stop "$other"
  fi
  if k3d cluster list -o json | jq -e --arg name "$CLUSTER" '.[] | select(.name == $name)' >/dev/null; then
    k3d cluster start "$CLUSTER"
  else
    k3d cluster create "$CLUSTER" --config "$config"
  fi
  k3d kubeconfig merge "$CLUSTER" --kubeconfig-merge-default --kubeconfig-switch-context=false >/dev/null
  k wait --for=condition=Ready nodes --all --timeout=300s
  for ns in argocd dev; do
    k create namespace "$ns" --dry-run=client -o yaml | k apply -f -
  done
  local manifest
  manifest=$(mktemp)
  curl -fsSL --retry 5 "https://raw.githubusercontent.com/argoproj/argo-cd/$ARGOCD_VERSION/manifests/install.yaml" -o "$manifest"
  k -n argocd apply --server-side --force-conflicts -f "$manifest"
  rm -f "$manifest"
  k wait --for=condition=Established crd/applications.argoproj.io --timeout=120s
  k -n argocd patch configmap argocd-cm --type merge -p '{"data":{"timeout.reconciliation":"30s","timeout.reconciliation.jitter":"0s"}}'
  k -n argocd rollout restart deployment/argocd-repo-server statefulset/argocd-application-controller
  k -n argocd rollout status deployment --timeout=600s
  k -n argocd rollout status statefulset --timeout=600s
}

verify_playground() {
  local version=${1:-v1}
  [[ $version == v1 || $version == v2 ]] || { echo 'Expected version must be v1 or v2.' >&2; return 1; }
  for attempt in {1..120}; do
    if k -n argocd get application playground -o json | jq -e '.status.sync.status == "Synced" and .status.health.status == "Healthy"' >/dev/null &&
       k -n dev get deployment playground -o json | jq -e --arg image "wil42/playground:$version" '.spec.template.spec.containers[0].image == $image' >/dev/null &&
       curl -fsS --max-time 5 http://localhost:8888/ | jq -e --arg version "$version" '.status == "ok" and .message == $version'; then
      k -n dev rollout status deployment/playground --timeout=120s
      k -n argocd get application playground
      return 0
    fi
    sleep 5
  done
  k -n argocd get application playground -o yaml
  echo "Timed out waiting for $version." >&2
  return 1
}

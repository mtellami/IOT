#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
repo=mtellami/mtellami-iot-gitops
gh auth status
if ! gh repo view "$repo" >/dev/null 2>&1; then
  gh repo create "$repo" --public
fi
[[ $(gh repo view "$repo" --json visibility --jq .visibility) == PUBLIC ]] || { echo 'GitOps repository must be public.' >&2; exit 1; }
mkdir -p .state
if [[ ! -d .state/gitops/.git ]]; then
  gh repo clone "$repo" .state/gitops
fi
git -C .state/gitops config user.name mtellami
git -C .state/gitops config user.email mtellami@users.noreply.github.com
git -C .state/gitops fetch origin
if git -C .state/gitops show-ref --verify --quiet refs/remotes/origin/main; then
  echo 'The main branch already exists; preserving its history.'
  exit 0
fi
git -C .state/gitops switch -C main
cp confs/workload/*.yaml .state/gitops/
git -C .state/gitops add deployment.yaml service.yaml
git -C .state/gitops -c user.name=mtellami -c user.email=mtellami@users.noreply.github.com commit -m 'Deploy playground v1'
git -C .state/gitops -c credential.helper= -c 'credential.helper=!gh auth git-credential' push -u origin main

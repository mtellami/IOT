#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
source versions.sh
[[ $(uname -m) == x86_64 ]] || { echo 'An x86_64 Debian VM is required.' >&2; exit 1; }
source /etc/os-release
[[ $ID == debian && $VERSION_CODENAME == trixie ]] || { echo 'Use Debian 13 (trixie).' >&2; exit 1; }
sudo apt-get update
sudo apt-get install -y ca-certificates curl git jq gh openssl
sudo install -m 0755 -d /etc/apt/keyrings
sudo curl -fsSL --retry 5 https://download.docker.com/linux/debian/gpg -o /etc/apt/keyrings/docker.asc
sudo chmod a+r /etc/apt/keyrings/docker.asc
cat <<SOURCES | sudo tee /etc/apt/sources.list.d/docker.sources >/dev/null
Types: deb
URIs: https://download.docker.com/linux/debian
Suites: trixie
Components: stable
Architectures: amd64
Signed-By: /etc/apt/keyrings/docker.asc
SOURCES
sudo apt-get update
docker_version="5:29.10.1-1~debian.13~trixie"
sudo apt-get install -y "docker-ce=$docker_version" "docker-ce-cli=$docker_version" containerd.io docker-buildx-plugin docker-compose-plugin
sudo systemctl enable --now docker
sudo usermod -aG docker "$USER"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
curl -fsSL --retry 5 "https://github.com/k3d-io/k3d/releases/download/$K3D_VERSION/k3d-linux-amd64" -o "$tmp/k3d"
curl -fsSL --retry 5 "https://dl.k8s.io/release/$KUBECTL_VERSION/bin/linux/amd64/kubectl" -o "$tmp/kubectl"
curl -fsSL --retry 5 "https://dl.k8s.io/release/$KUBECTL_VERSION/bin/linux/amd64/kubectl.sha256" -o "$tmp/kubectl.sha256"
printf '%s  %s\n' "$(cat "$tmp/kubectl.sha256")" "$tmp/kubectl" | sha256sum --check
curl -fsSL --retry 5 "https://github.com/argoproj/argo-cd/releases/download/$ARGOCD_VERSION/argocd-linux-amd64" -o "$tmp/argocd"
sudo install -m 0755 "$tmp/"{k3d,kubectl,argocd} /usr/local/bin/
if ! docker info >/dev/null 2>&1; then
  echo 'Log out and back in to activate Docker group membership.'
fi

#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/common.sh"
CLUSTER=iot-p3
k3d cluster list
k get namespaces
verify_playground "${1:-v1}"

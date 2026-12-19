#!/usr/bin/env bash
set -euo pipefail
source /etc/os-release
[[ $ID == debian && $VERSION_ID == 13 ]] || { echo 'Expected Debian 13.' >&2; exit 1; }
[[ -r /dev/kvm && -w /dev/kvm ]] || { echo 'Nested KVM is unavailable to this user.' >&2; exit 1; }
grep -Eq '(^| )(vmx|svm)( |$)' /proc/cpuinfo
virsh -c qemu:///system list --all
vagrant --version
vagrant plugin list
getent hosts vagrant.almalinux.org
curl -fsSL --connect-timeout 10 --max-time 30 https://vagrant.almalinux.org/almalinux/10-x86_64_v2.json -o /dev/null
ip -4 route
free -h
df -h /

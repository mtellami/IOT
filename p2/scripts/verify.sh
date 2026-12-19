#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
url=http://192.168.56.110
for pair in app1.com:1 app2.com:2 unknown.test:3 192.168.56.110:3; do
  host=${pair%:*}
  expected=${pair#*:}
  curl -fsS --retry 15 --retry-all-errors --retry-delay 2 -H "Host: $host" "$url" | grep -F "<h1>App $expected</h1>"
done
vagrant ssh mtellamiS -c 'kubectl get deployments,pods,ingress -o wide'
for pair in app1:1 app2:3 app3:1; do
  actual=$(vagrant ssh mtellamiS -c "kubectl get deployment ${pair%:*} -o jsonpath='{.status.readyReplicas}'" | tr -d '\r')
  test "$actual" = "${pair#*:}"
done
pods=$(for i in {1..30}; do curl -fsSI -H 'Host: app2.com' "$url" | awk 'tolower($1)=="x-pod-hostname:" {print $2}'; done | sort -u)
printf '%s\n' "$pods"
test "$(printf '%s\n' "$pods" | grep -c app2-)" -eq 3

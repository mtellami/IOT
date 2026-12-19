#!/usr/bin/env bash
set -euo pipefail
BONUS_DIR=$(cd "$(dirname "$0")/.." && pwd)
source "$BONUS_DIR/../p3/scripts/common.sh"
CLUSTER=iot-bonus
url=http://gitlab.iot.test:8081
project=root/mtellami-iot-gitops
state="$BONUS_DIR/.state"
umask 077
mkdir -p "$state"
if [[ ! -s "$state/gitlab-token" ]] || ! curl -fsS -H "PRIVATE-TOKEN: $(cat "$state/gitlab-token")" "$url/api/v4/user" >/dev/null; then
  token=$(openssl rand -hex 10)
  # Create a local API/write token without exposing it in command arguments.
  printf '%s' "$token" | k -n gitlab exec -i gitlab-0 -- gitlab-rails runner '
    user = User.find_by_username!("root")
    pat = user.personal_access_tokens.create!(name: "iot-bootstrap", scopes: ["api", "write_repository"], expires_at: 30.days.from_now)
    pat.set_token(STDIN.read.strip)
    pat.save!
  '
  printf '%s\n' "$token" > "$state/gitlab-token"
fi
token=$(cat "$state/gitlab-token")
if ! curl -fsS -H "PRIVATE-TOKEN: $token" "$url/api/v4/projects/root%2Fmtellami-iot-gitops" >/dev/null; then
  curl -fsS -H "PRIVATE-TOKEN: $token" --data 'name=mtellami-iot-gitops&visibility=public' "$url/api/v4/projects" | jq -e '.id'
fi
export GITLAB_TOKEN="$token"
export GIT_TERMINAL_PROMPT=0
# Credential helper reads the token at runtime; remote URL remains credential-free.
gitlab_git() {
  git -c credential.helper= -c 'credential.helper=!f() { printf "username=root\npassword=%s\n" "$GITLAB_TOKEN"; }; f' "$@"
}
if [[ ! -d "$state/gitops/.git" ]]; then
  gitlab_git clone "$url/$project.git" "$state/gitops"
fi
git -C "$state/gitops" config user.name mtellami
git -C "$state/gitops" config user.email mtellami@users.noreply.github.com
gitlab_git -C "$state/gitops" fetch origin
if git -C "$state/gitops" show-ref --verify --quiet refs/remotes/origin/main; then
  echo 'The main branch already exists; preserving its history.'
  exit 0
fi
git -C "$state/gitops" switch -C main
cp "$P3_DIR"/confs/workload/*.yaml "$state/gitops/"
git -C "$state/gitops" add deployment.yaml service.yaml
git -C "$state/gitops" -c user.name=mtellami -c user.email=mtellami@users.noreply.github.com commit -m 'Deploy playground v1'
gitlab_git -C "$state/gitops" push -u origin main

#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
mkdir -p "$work/bin"
cat >"$work/bin/getent" <<'GETENT'
#!/usr/bin/env bash
exit 2
GETENT
chmod 0700 "$work/bin/getent"
PATH="$work/bin:$PATH" APPLY=0 BUILD=0 START=0 ROOT="$ROOT" \
  SERVICE_USER=browser-ssh SERVICE_UID=31002 SERVICE_GID=31002 \
  SERVICE_HOME=/home/browser-ssh INSTALL_DIR=/home/browser-ssh/app \
  CONFIG_DIR=/etc/browser-ssh-gateway "$ROOT/deploy/install.sh" >"$work/output"
grep -F '[dry-run] useradd --uid 31002 --gid 31002 --create-home' "$work/output" >/dev/null
while read -r path; do
  grep -Fx "[dry-run] install -d -o browser-ssh -g browser-ssh -m 0700 $path" "$work/output" >/dev/null
done < <(sed -n 's/^ReadWritePaths=//p' "$ROOT/deploy/browser-ssh-gateway.service")
printf 'fresh gateway installation dry-run tests passed\n'

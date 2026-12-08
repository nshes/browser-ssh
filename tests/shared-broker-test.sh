#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
relay="$work/reviewed checkout"
entrypoints=(deploy/install-broker.sh deploy/configure-target.sh
  tests/broker-policy-test.sh tests/broker-hybrid-test.sh tests/configure-target-test.sh)
for entrypoint in "${entrypoints[@]}"; do
  mkdir -p "$relay/broker/browser-ssh/$(dirname "$entrypoint")"
  cat >"$relay/broker/browser-ssh/$entrypoint" <<'FIXTURE'
#!/usr/bin/env bash
set -euo pipefail
cd "$ROOT"
pwd -P
printf '<%s>\n' "$@"
exit "${FIXTURE_EXIT:-0}"
FIXTURE
  chmod 0700 "$relay/broker/browser-ssh/$entrypoint"
  VM_SSH_RELAY_ROOT="$relay" ROOT=/unused "$ROOT/$entrypoint" 'argument with spaces' '*' >"$work/output"
  printf '%s\n<argument with spaces>\n<*>\n' "$relay/broker/browser-ssh" >"$work/expected"
  cmp "$work/expected" "$work/output"
done

if VM_SSH_RELAY_ROOT="$work/missing" "$ROOT/deploy/install-broker.sh" >"$work/output" 2>&1; then
  printf 'missing explicit checkout was accepted\n' >&2
  exit 1
fi
grep -F 'set VM_SSH_RELAY_ROOT' "$work/output" >/dev/null
if VM_SSH_RELAY_ROOT="$relay" "$ROOT/deploy/shared-broker.sh" ../../outside >"$work/output" 2>&1; then
  printf 'unknown entrypoint was accepted\n' >&2
  exit 1
fi
grep -Fx 'unknown shared broker entrypoint' "$work/output" >/dev/null
if VM_SSH_RELAY_ROOT="$relay" FIXTURE_EXIT=42 "$ROOT/deploy/configure-target.sh" >"$work/output"; then
  printf 'shared command failure was swallowed\n' >&2
  exit 1
else
  [[ "$?" == 42 ]]
fi

# A fresh clone can use a reviewed sibling without configuring an environment variable.
mkdir -p "$work/siblings/browser-ssh/deploy"
cp "$ROOT/deploy/shared-broker.sh" "$ROOT/deploy/install-broker.sh" "$work/siblings/browser-ssh/deploy/"
cp -a "$relay" "$work/siblings/openstack-vm-ssh-relay"
env -u VM_SSH_RELAY_ROOT "$work/siblings/browser-ssh/deploy/install-broker.sh" >"$work/output"
printf '%s\n<>\n' "$work/siblings/openstack-vm-ssh-relay/broker/browser-ssh" >"$work/expected"
cmp "$work/expected" "$work/output"
printf 'shared broker compatibility tests passed\n'

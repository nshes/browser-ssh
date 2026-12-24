#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
cat > "$tmp/ssh" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$@"
EOF
chmod +x "$tmp/ssh"
export BROWSER_SSH_BROKER_SSH_BIN="$tmp/ssh"
BROWSER_SSH_BROKER_HYBRID_ONLY=true "$root/deploy/browser-ssh-broker-client" --target default --mode inspect --remote-path /home/operator > "$tmp/args"
for option in KexAlgorithms=mlkem768x25519-sha256 HostKeyAlgorithms=ssh-mldsa44-ed25519 PubkeyAcceptedAlgorithms=ssh-mldsa44-ed25519 StrictHostKeyChecking=yes; do
  grep -Fx "$option" "$tmp/args" >/dev/null
done
BROWSER_SSH_BROKER_HYBRID_ONLY=false "$root/deploy/browser-ssh-broker-client" --target default --mode inspect --remote-path /home/operator > "$tmp/args"
if grep -q 'mldsa44\|mlkem768' "$tmp/args"; then
  printf 'default client unexpectedly required hybrid algorithms\n' >&2
  exit 1
fi
if BROWSER_SSH_BROKER_HYBRID_ONLY=invalid "$root/deploy/browser-ssh-broker-client" --target default --mode inspect 2>/dev/null; then
  exit 1
fi
printf 'broker client hybrid policy: PASS\n'

#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
cat >"$work/ssh" <<'SSH'
#!/usr/bin/env bash
printf '%s\n' "$@"
SSH
chmod 0700 "$work/ssh"
# Replace the committed client's absolute SSH executable only in this temporary fixture.
sed 's@exec /usr/bin/ssh @exec "$BROWSER_SSH_BROKER_SSH_BIN" @' \
  "$ROOT/deploy/browser-ssh-broker-client" >"$work/client"
chmod 0700 "$work/client"
client() {
  BROWSER_SSH_BROKER_SSH_BIN="$work/ssh" "$work/client" "$@"
}

client --target default --mode terminal >"$work/terminal"
[[ "$(head -n 1 "$work/terminal")" == -tt ]]
[[ "$(tail -n 1 "$work/terminal")" == 'v1 default terminal 104857600 -' ]]
for option in ClearAllForwardings=yes ForwardAgent=no IdentitiesOnly=yes \
  StrictHostKeyChecking=yes PermitLocalCommand=no PasswordAuthentication=no; do
  grep -Fx -- "$option" "$work/terminal" >/dev/null
done
path='/home/operator/uploads/한글 file;$(literal)'
encoded="$(printf '%s' "$path" | base64 -w 0 | tr '+/' '-_' | tr -d '=')"
client --target default --mode upload --max-bytes 3 --remote-path "$path" >"$work/upload"
[[ "$(head -n 1 "$work/upload")" == -T ]]
[[ "$(tail -n 1 "$work/upload")" == "v1 default upload 3 $encoded" ]]
for mode in inspect download-file download-archive; do
  client --target canary --mode "$mode" --max-bytes 2147483648 --remote-path /home/operator >"$work/download"
  [[ "$(tail -n 1 "$work/download")" == "v1 canary $mode 2147483648 "* ]]
done
expect_rejected() {
  if client "$@" >"$work/output" 2>"$work/error"; then
    printf 'invalid client request was accepted\n' >&2
    exit 1
  fi
  [[ ! -s "$work/output" && -s "$work/error" ]]
}
expect_rejected --target ../default
expect_rejected --target default --mode unsupported
expect_rejected --target default --mode upload --remote-path relative
expect_rejected --target default --mode upload --remote-path /home/operator/file --max-bytes 104857601
expect_rejected --target default --mode inspect --remote-path /home/operator --max-bytes 2147483649
printf 'broker client protocol tests passed\n'

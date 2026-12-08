#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RELAY_ROOT="${VM_SSH_RELAY_ROOT:-${SCRIPT_DIR}/../../openstack-vm-ssh-relay}"
BROKER_ROOT="${RELAY_ROOT}/broker/browser-ssh"
case "${1:-}" in
  deploy/install-broker.sh|deploy/configure-target.sh|tests/broker-policy-test.sh|tests/broker-hybrid-test.sh|tests/configure-target-test.sh)
    ENTRYPOINT="$1" ;;
  *) printf 'unknown shared broker entrypoint\n' >&2; exit 2 ;;
esac
shift
if [[ ! -x "${BROKER_ROOT}/${ENTRYPOINT}" ]]; then
  printf 'shared Browser SSH broker is unavailable: %s\n' "${BROKER_ROOT}/${ENTRYPOINT}" >&2
  printf 'set VM_SSH_RELAY_ROOT to a reviewed local openstack-vm-ssh-relay checkout\n' >&2
  exit 1
fi
ROOT="$BROKER_ROOT" exec "${BROKER_ROOT}/${ENTRYPOINT}" "$@"

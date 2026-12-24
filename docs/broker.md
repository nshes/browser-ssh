# Standalone Browser SSH broker

Browser SSH ships both ends of the SSH connection in this checkout.
[Install the gateway first](../README.md#install), then run the
[broker installer](../deploy/install-broker.sh) and
[register a target](../deploy/configure-target.sh). The installers keep the
existing service names, accounts and credential paths. Review
[service account IDs](uid-migration.md) before upgrading.

## Purpose

The broker prevents the web application from reading target SSH keys or
selecting arbitrary network destinations. It runs behind a dedicated OpenSSH
daemon bound to `127.0.0.1:10022`.

The gateway-to-broker key is not a target credential. The broker sshd always
executes `/usr/local/libexec/browser-ssh-broker`, regardless of the requested
remote command.

## Protocol

The [client](../deploy/browser-ssh-broker-client) sends a single SSH command.
The [broker sshd](../deploy/browser-ssh-broker-sshd.conf) supplies it to the
[forced command](../deploy/browser-ssh-broker) as `SSH_ORIGINAL_COMMAND`.

```text
v1 <target-id> <mode> <max-bytes> <base64url-path-or-dash>
```

Allowed modes:

- `terminal`
- `upload`
- `inspect`
- `download-file`
- `download-archive`

Target IDs start with a letter or digit and contain up to 64 letters, digits,
dots, underscores or hyphens in total. Terminal requests use `-` for the path.
Other operations use an absolute path encoded as unpadded base64url. The broker
checks each decoded path against its operation root and repeats the check on
the target after resolving symlinks.

The byte count is `0` or a positive decimal integer without leading zeroes.
Uploads accept at most 100 MiB (104,857,600 bytes). The remote command limits
the bytes written with `head -c`. Other modes accept counts up to 2 GiB
(2,147,483,648 bytes). For downloads, the count limits the request. The broker
streams the full file or ZIP because truncation could corrupt the result.
The gateway checks the inspected size and counts actual output bytes, closing
the process on overflow. Any other client must enforce its own output limit
because a file can change after inspection.

## Target Configuration

Each target has a root-managed `/etc/browser-ssh-broker/targets/<target-id>.conf`.
The broker parses the [example format](../deploy/target.conf.example) as
`KEY=value` records. It rejects duplicate and unknown keys and never runs
the file as shell code.

The registration helper verifies the host fingerprint before publishing
changes. It creates a new pin file for each update and atomically replaces
the target configuration. Retain earlier pin files while saved configurations
refer to them.

The key and known-hosts paths must remain under their corresponding broker
configuration directories. Upload and download roots must remain inside the
declared remote home.

`TARGET_AUTH_MODE` defaults to `static-key`. The opt-in `hybrid-cert` mode uses
`TARGET_CA_KEY` under the broker's `ca/` directory instead of `TARGET_KEY`,
`TARGET_SSH_KEYGEN_BIN` to issue a fresh hybrid key and certificate per
connection, and `TARGET_CERT_TTL_SECONDS` (default 300, range 60–900).
`TARGET_SSH_BIN` selects the target client. `TARGET_HOST_KEY_TYPE` defaults to
`ed25519`; `mldsa44-ed25519` pins a hybrid host-key algorithm. See the
[staged rollout](hybrid-certificates.md) for supported versions and rollback.

## OS Separation

| Component | Account | Credential access |
|---|---|---|
| Gateway | `browser-ssh` | Broker client key only |
| Broker sshd master | root | Broker host key and authorized gateway key |
| Broker forced command | `browser-ssh-broker` | Target registry and target keys |
| Tunnel | deployment choice | Tunnel token only |

The gateway systemd sandbox marks `/etc/browser-ssh-broker` inaccessible. The
broker is a separate sshd child and does not inherit the gateway mount
namespace. Optional paths prefixed with `-` in the
[gateway unit](../deploy/browser-ssh-gateway.service) are blocked when present.
The host does not need to provide those paths.

## Provider Boundary

The standalone gateway selects one target ID through `BROWSER_SSH_TARGET_ID`.
The broker trusts the gateway key for all registered IDs. Keep the registry
limited to the intended trust boundary. An application
[embedding the core](embedding.md) must authorize the user and target before
starting a session. Keep host names, key paths and SSH options out of browser
requests.

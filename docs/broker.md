# SSH Broker

The server implementation, deployment assets and policy tests are maintained in
`openstack-vm-ssh-relay/broker/browser-ssh/`. This repository maintains the broker
client and documents its contract with the gateway. Existing install, target
configuration and broker test scripts delegate to a reviewed local shared
checkout selected by `VM_SSH_RELAY_ROOT` or a sibling
`openstack-vm-ssh-relay` directory; they never fetch code. No installed service,
account, credential path or privilege changes as a result of the source move.

The planned public location is `https://github.com/nshes/openstack-vm-ssh-relay`.
It remains a local dependency until publication. The intended compatible pair
is the `v0.2.1` tag in each repository; keep both revisions fixed when deploying.

## Purpose

The broker prevents the web application from reading target SSH keys or
selecting arbitrary network destinations. It runs behind a dedicated OpenSSH
daemon bound to `127.0.0.1:10022`.

The gateway-to-broker key is not a target credential. The broker sshd always
executes `/usr/local/libexec/browser-ssh-broker`, regardless of the requested
remote command.

## Protocol

The broker client sends one versioned command through `SSH_ORIGINAL_COMMAND`:

```text
v1 <target-id> <mode> <max-bytes> <base64url-path-or-dash>
```

Allowed modes:

- `terminal`
- `upload`
- `inspect`
- `download-file`
- `download-archive`

Target IDs use at most 64 letters, numbers, dots, underscores or hyphens. Paths
are base64url-encoded to avoid shell tokenization and are decoded as data. The
broker rejects unknown fields, extra fields, invalid sizes and paths outside
the configured operation root.

## Target Configuration

Target files contain only recognized `KEY=value` records. They are parsed
without `source` or `eval`.

```text
TARGET_HOST=192.0.2.10
TARGET_PORT=22
TARGET_USER=operator
TARGET_KEY=/etc/browser-ssh-broker/keys/default
TARGET_KNOWN_HOSTS=/etc/browser-ssh-broker/known-hosts/default
TARGET_REMOTE_HOME=/home/operator
TARGET_UPLOAD_ROOT=/home/operator/uploads
TARGET_DOWNLOAD_ROOT=/home/operator
```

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
namespace.

## Provider Boundary

The static target registry is the initial provider. Dynamic inventory systems
such as OpenStack should resolve their instance authorization and address
before creating or selecting a broker target. They must not bypass the broker
by passing raw host or key parameters to the gateway.

The shared relay also contains a Python gateway/provider transport. Its provider
protocol and this standalone Bash broker's `v1` command grammar are separate;
moving their sources into the same repository does not make them interchangeable.

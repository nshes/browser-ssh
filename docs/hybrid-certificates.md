# Short-lived hybrid SSH user certificates

The default remains a target-specific static Ed25519 key. A target can opt into
`TARGET_AUTH_MODE=hybrid-cert`: every terminal, upload, inspection and download
connection gets a fresh ML-DSA-44 + Ed25519 user key and certificate, signed by
a target-specific CA of the same type. A failed hybrid connection does not fall
back to a static key, another CA type, a password or an SSH agent.

This is a composite signature, not standalone ML-DSA. OpenSSH 10.6 changed its
name to `ssh-mldsa44-ed25519`; experimental keys with `@openssh.com` must be
regenerated. OpenSSH 10.6p2 also enabled that type for CA signatures. Use
10.6p2 or newer for the broker's client/keygen and the target's sshd. These are
the currently supported algorithm names:

| Use | Algorithm |
|---|---|
| User key and CA key/signature | `ssh-mldsa44-ed25519` |
| User certificate | `ssh-mldsa44-ed25519-cert` |
| Optional hybrid host key | `ssh-mldsa44-ed25519` |

See the upstream [10.6 release notes](https://www.openssh.org/txt/release-10.6)
and [10.6p2 CA-signature fix](https://www.openssh.org/txt/release-10.6p2).
Standalone ML-DSA cannot be selected through this implementation. Adopting it
later requires compatible released client, server, certificate and CA formats
and a separate migration; it is not a setting to enable today.

## Stage before switching the gateway

1. Install the newer OpenSSH tools alongside the distribution's tools. The
   example prefix is `/opt/browser-ssh-openssh/current`. Keep the current target
   listener and static authorization available during the rollout. The broker
   installer copies the updated broker executable; a gateway Java rebuild is
   unnecessary for this feature.

   ```bash
   sudo APPLY=1 START=0 ./deploy/install-broker.sh
   /opt/browser-ssh-openssh/current/bin/ssh -Q key | grep mldsa
   ```

2. Register a **new target ID**, leaving the gateway's active target unchanged.
   Verify the target host fingerprint through an independent trusted channel.
   Choose `TARGET_HOST_KEY_TYPE=ed25519` for an existing Ed25519 host pin or
   `mldsa44-ed25519` for a separately provisioned hybrid host key. The latter
   also restricts the client to that host-key algorithm.

   ```bash
   read -r -p 'Verified host fingerprint (SHA256:...) ' fingerprint
   sudo APPLY=1 \
     TARGET_ID=hybrid-canary \
     TARGET_HOST=192.0.2.10 TARGET_PORT=2222 TARGET_USER=operator \
     TARGET_REMOTE_HOME=/home/operator \
     TARGET_AUTH_MODE=hybrid-cert \
     TARGET_SSH_BIN=/opt/browser-ssh-openssh/current/bin/ssh \
     TARGET_HOST_KEY_TYPE=mldsa44-ed25519 \
     TARGET_HOST_KEY_SHA256="$fingerprint" \
     ./deploy/configure-target.sh
   ```

   `ssh-keygen` and `ssh-keyscan` default to siblings of `TARGET_SSH_BIN`.
   Override them with `TARGET_SSH_KEYGEN_BIN` and `TARGET_SSH_KEYSCAN_BIN` when
   needed. `TARGET_CERT_TTL_SECONDS` defaults to 300 and accepts 60–900 seconds.
   The helper checks the host pin and performs a hybrid certificate-signing
   preflight before publishing the target. It serializes updates per target,
   preserves an existing CA, writes a new pin file and atomically replaces the
   target configuration. Earlier pin files remain usable by saved configs.

3. Add the printed **public** CA authorization line to the remote account's
   `authorized_keys`. Never copy the CA private key to the gateway, browser or
   target. The generated entry has this form:

   ```text
   cert-authority,principals="operator",restrict,pty ssh-mldsa44-ed25519 <public-key>
   ```

   It limits the principal to the configured remote username, disables agent,
   TCP and X11 forwarding and user rc files, and permits the terminal PTY.
   Carry over any existing source-address or forced-command restrictions on
   that account's authorization lines. Certificates clear all default
   extensions and add `permit-pty` only for terminal requests. The identity is the remote
   account; this protocol does not put the Access email into the certificate.

4. Exercise the new target through the existing localhost broker before
   changing the gateway. Verify target sshd logs show a hybrid user certificate
   and hybrid CA signature, and check terminal PTY/resize plus file transfer.

   ```bash
   sudo -u browser-ssh /home/browser-ssh/bin/browser-ssh-broker-client \
     --target hybrid-canary --mode inspect --remote-path /home/operator
   sudo -u browser-ssh /home/browser-ssh/bin/browser-ssh-broker-client \
     --target hybrid-canary --mode terminal
   ```

5. Set `BROWSER_SSH_TARGET_ID=hybrid-canary` in the gateway's existing environment
   file and restart `browser-ssh-gateway`. Keep the old target configuration,
   static public authorization and listener for the agreed rollback period.
   Remove obsolete target authorizations only after successful acceptance.

## Rollback and credential boundaries

Set `BROWSER_SSH_TARGET_ID` back to the previous target ID and restart the
gateway. This restores its earlier port, static key and pinned host record;
the staging helper leaves them intact when a new target ID is used. If editing
an existing target instead, save its full `.conf` first: an atomic restoration
of that file also restores its referenced earlier pin. Do not delete old pin
files while saved configurations depend on them.

CA private keys live under `/etc/browser-ssh-broker/ca`, owned by root and
readable only by the broker group (`0640`, directory `0750`). The gateway's
existing systemd sandbox blocks the entire broker configuration directory.
The installer uses a private `0600` staging copy when root invokes keygen;
OpenSSH rejects root's direct use of a root-owned group-readable private key.
The broker retains the authority to sign certificates: compromising it can
still grant target access. A short certificate does not remove that trust.

The broker makes a private, unique temporary directory for each connection,
with a `0600` ephemeral key. It removes the directory on normal exit, SSH
failure, SIGHUP, SIGINT and SIGTERM, and stops its SSH child on those signals.
The existing broker service has `PrivateTmp=true`; without systemd, the same
files are protected by their directory permissions. SIGKILL, a host crash or
power failure bypass cleanup; service-private temporary files are cleared
with the service lifecycle. Use a writable tmpfs `TMPDIR` when memory-backed
storage is required.

Certificates start 30 seconds in the past for clock skew and expire after the
configured TTL from issuance. Expiry prevents a new authentication; it does
not terminate an established session. Existing gateway session limits still
apply. Removing the CA authorization line revokes new logins with that CA and
also leaves existing sessions running.

The client permits both `ssh-mldsa44-ed25519-cert` and its underlying
`ssh-mldsa44-ed25519` algorithm because OpenSSH needs the latter to match the
certificate to its private key. The ephemeral raw public key is never installed
on the target; configure the dedicated target listener with
`PubkeyAcceptedAlgorithms ssh-mldsa44-ed25519-cert` for certificate-only login.
No classical user key algorithm is permitted by the hybrid client.

This feature changes broker-to-target user authentication. A hybrid host key
is separately optional; the default target host pin and the gateway-to-broker
hop remain Ed25519 by default. To migrate that hop separately, first stage a
10.6p2+ broker daemon, a hybrid host key and verified pin, and a service-owned
hybrid client key with the same forced-command authorization restrictions.
Set `BROWSER_SSH_BROKER_SSH_BIN` to the newer SSH client and
`BROWSER_SSH_BROKER_HYBRID_ONLY=true`; set the existing broker key and known-host
environment variables to the newly staged files. This forces ML-KEM KEX,
hybrid host authentication and hybrid client authentication without fallback.
Test an inspection through the broker before restarting the gateway. Keep the
old keys, pin and environment file for rollback. Key exchange and browser HTTPS/Tunnel authentication are
separate layers. Enabling this mode alone does not claim quantum resistance
for the whole path.

## Local validation

```bash
./tests/broker-client-hybrid-test.sh
./tests/broker-policy-test.sh
./tests/broker-hybrid-test.sh
./tests/configure-target-test.sh
BROWSER_SSH_TEST_KEYGEN=/opt/browser-ssh-openssh/current/bin/ssh-keygen \
  ./tests/broker-hybrid-test.sh
```

The default tests use controlled local tools and cover fail-closed selection,
CA type/path checks, certificate lifetime bounds, distinct per-request keys,
restricted options, SSH failure status, signal cleanup and failed staging
without replacing an existing configuration/pin. The final command additionally
creates real hybrid keys/certificates and checks their key type, CA signature
and extensions. None of these local checks establishes remote target
compatibility; the staged broker canary does that.

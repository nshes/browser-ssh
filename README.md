# Browser SSH

Self-hosted browser terminal for SSH-accessible Linux hosts. The web gateway
is protected by Cloudflare Access and cannot read the SSH keys used for target
servers. A dedicated localhost OpenSSH broker owns those keys and resolves a
configured target ID to a fixed host, port, user and path policy.

**One checkout includes the gateway, broker, deployment scripts and tests.**
Register a reachable Linux host, VM or bare-metal server with the
[standalone broker](docs/broker.md) and select it with `BROWSER_SSH_TARGET_ID`.
No OpenStack deployment, portal account or separate relay is required.

## Key Features

- right-click copies the current terminal selection, or pastes from the
  clipboard when no text is selected
- two independent SSH panes, shown side by side on desktop and stacked on
  narrow screens
- xterm.js terminal with resize, Ctrl/Cmd-click links and IME support
- streamed file upload and single-use file or directory download
- Cloudflare Access identity validation at the application origin
- isolated SSH broker with target-only keys and pinned host keys
- configurable session concurrency, idle, duration, input-rate and transfer
  limits
- provider-neutral Java core for embedding the terminal protocol and session
  policy in another Spring application

The repository contains two Maven modules:

- `browser-ssh-core`: provider-neutral terminal messages, dimensions, idle and
  hard-duration tracking, and input-rate enforcement for embedding in another
  Java application.
- `browser-ssh-gateway`: the standalone Cloudflare Access application shown
  below.

The [deployment directory](deploy/) contains the broker client, forced command,
loopback sshd configuration, service units and target registration helper.
Applications embedding the [Java core](docs/embedding.md) supply their own
identity, inventory and authorization logic.

This is an independent project and is not affiliated with, endorsed by or
sponsored by Cloudflare. Cloudflare product names are used only to describe
the supported integration.

## Project Status

This is an early public release maintained for a small, owner-operated
deployment. The security boundary is deliberate and tested, but the project has
not received an independent security audit. Pin a reviewed revision, test the
deployment in your environment and do not expose the application listeners
directly to the Internet.

## Non-goals

- multi-tenant shell hosting or arbitrary destination SSH
- browser-side storage of SSH credentials
- replacing target account authorization, auditing or operating-system
  hardening
- automatically trusting a target host key

## Architecture

```text
browser
  -> Cloudflare Access
  -> cloudflared
  -> Browser SSH Gateway (127.0.0.1:9999, user browser-ssh)
  -> constrained gateway key
  -> Broker sshd (127.0.0.1:10022, forced command)
  -> browser-ssh-broker
  -> pinned target host key + target-only private key
  -> configured SSH target
```

Cloudflare Access authenticates users and enforces the access policy.
Cloudflare Tunnel forwards requests to the gateway.

In the maintainer's deployment, `cloudflared` establishes an outbound tunnel
to Cloudflare. The gateway, management endpoint and broker SSH service listen
only on loopback, so their ports do not need to be exposed directly to the
Internet.

The gateway receives only a target ID such as `default`. It does not accept a
host, user, port, private-key path or arbitrary SSH option from the browser.

## Security Boundary

- Gateway and management listeners bind to loopback by default.
- Cloudflare Access JWT signature, issuer, audience, expiry and email are
  independently verified at the origin.
- WebSocket and state-changing HTTP requests require the configured HTTPS
  Origin.
- The gateway key can log in only to the localhost broker and is constrained by
  the broker sshd forced command.
- Target keys and target registry files are readable only by the broker.
- Every target uses a pinned `known_hosts` file. Trust-on-first-use is rejected
  by the target configuration helper.
- The broker enforces target IDs, operations, declared size limits and transfer
  roots. The gateway also counts actual download bytes as it streams.
- Agent, TCP, X11 and local-command forwarding are disabled on both SSH hops.
- Terminal sessions have concurrency, input-rate, idle and hard-duration
  limits.
- File-transfer sockets and remote inspection/download processes have separate
  concurrency limits; inactive WebSockets have a finite timeout.

This remains a full shell on the configured target. Compromise of an allowed
Cloudflare Access identity can exercise all permissions granted to the target
account. This project is not a multi-tenant shell hosting platform.

See [Threat Model](docs/threat-model.md) and [Broker Protocol](docs/broker.md).
Applications embedding the core module should also read the
[Embedding Guide](docs/embedding.md).
Report suspected vulnerabilities through the private process in
[Security Policy](SECURITY.md), not a public issue.

## Requirements

- A Linux gateway host with systemd, Bash, OpenSSH client and server, OpenSSL,
  GNU coreutils, `flock`, `curl`, `zip` and Java 21 at `/usr/bin/java`
- Maven 3.9 and JDK 21, or Docker with `maven:3.9-eclipse-temurin-21`
- A Cloudflare Access application and Tunnel for browser access
- A reachable Linux SSH target with a Bash login shell, GNU coreutils, GNU
  findutils, `awk`, `grep` and `/usr/bin/zip` for directory downloads
- An independently verified Ed25519 host-key fingerprint for the target

## Build

```bash
git clone --branch v0.3.0 https://github.com/nshes/browser-ssh.git
cd browser-ssh
mvn verify
```

To build with Docker, run this in the same checkout in place of `mvn verify`.

```bash
sudo docker run --rm --network host \
  -v "$PWD:/workspace" \
  -w /workspace \
  maven:3.9-eclipse-temurin-21 \
  mvn --batch-mode verify
```

The installer expects `browser-ssh-gateway/target/browser-ssh-gateway-0.3.0.jar`.
Archive timestamps are fixed through `project.build.outputTimestamp`. Use the
same JDK and Maven toolchain when comparing release checksums.

## Install

Run the scripts from this checkout in order. Each defaults to a dry run.
Preview a command by omitting `sudo APPLY=1`. The broker installer checks for
the gateway account, and target registration checks for the broker account,
even during a preview.

When upgrading, [check the service account IDs](docs/uid-migration.md) and pass
any site-specific values to both the dry run and the installation. The service
names, key locations and target files remain unchanged. Review local unit and
sshd customizations before reinstalling because the installers replace these
files.

1. Install the gateway account, client and service without starting it.

```bash
sudo APPLY=1 BUILD=0 START=0 ./deploy/install.sh
```

2. Install the isolated broker account, keys and localhost sshd.

```bash
sudo APPLY=1 START=1 ./deploy/install-broker.sh
```

3. Verify the target's Ed25519 host key through a trusted channel, such as
   the target console. Replace the example host, user and paths below. Make
   sure the target account can access the transfer directories and create
   the upload directory on the target before using it.

```bash
read -r -p 'Verified host fingerprint (SHA256:...) ' fingerprint
sudo APPLY=1 \
  TARGET_ID=default \
  TARGET_HOST=192.0.2.10 \
  TARGET_PORT=22 \
  TARGET_USER=operator \
  TARGET_REMOTE_HOME=/home/operator \
  TARGET_UPLOAD_ROOT=/home/operator/uploads \
  TARGET_DOWNLOAD_ROOT=/home/operator \
  TARGET_HOST_KEY_SHA256="$fingerprint" \
  ./deploy/configure-target.sh
```

The helper prints a target-specific public key. Add it to the target account's
`authorized_keys` with agent, TCP and X11 forwarding disabled. Do not copy the
private key out of `/etc/browser-ssh-broker/keys`.

Targets with OpenSSH 10.6p2 or newer can opt into fresh ML-DSA-44 + Ed25519
user keys and short-lived certificates signed by a matching hybrid CA. See
[hybrid certificate rollout and rollback](docs/hybrid-certificates.md); the
existing static-key setup remains the default.

4. Edit `/etc/browser-ssh-gateway/browser-ssh.env`. The gateway installer
   creates it from [the environment example](deploy/browser-ssh.env.example)
   only if missing. Enter the values for your
   [Access application](docs/cloudflare-access.md#access-application) and match
   the target ID and paths to step 3.

```dotenv
BROWSER_SSH_ACCESS_TEAM_DOMAIN=example.cloudflareaccess.com
BROWSER_SSH_ACCESS_AUDIENCE=replace-with-access-aud
BROWSER_SSH_PUBLIC_ORIGIN=https://ssh.example.com
BROWSER_SSH_ALLOWED_EMAILS=operator@example.com
BROWSER_SSH_TARGET_ID=default
```

The example also documents the display label, transfer paths, broker connection
and terminal resource limits. Keep production secrets and identity values out of
the repository.

5. Start the gateway.

```bash
sudo systemctl enable --now browser-ssh-gateway.service
curl -fsS http://127.0.0.1:9998/actuator/health
```

6. Configure Cloudflare Access and Tunnel using
   [docs/cloudflare-access.md](docs/cloudflare-access.md).

## Target Registry

Each target is a root-managed file under:

```text
/etc/browser-ssh-broker/targets/<target-id>.conf
```

The [example target file](deploy/target.conf.example) shows the supported
settings. The broker parses the file as data without shell expansion. Keys and
pinned host records live in separate broker-only directories.

The gateway selects one target through `BROWSER_SSH_TARGET_ID`. The broker
accepts any registered ID from an authenticated gateway client. Register only
targets the gateway should be allowed to reach.

## File Transfer

- Upload: one stream per file, maximum 100 MiB (104,857,600 bytes) per file.
- Download: two-minute identity-bound single-use link, maximum 2 GiB.
- Transfer WebSockets and remote inspection/download processes have configurable
  concurrency limits. The defaults are two of each.
- Each gateway instance accepts only one upload at a time, even when multiple
  transfer WebSockets are open.
- Directory download: ZIP is streamed without a gateway-host temporary file.
- The gateway validates path syntax. The broker enforces the configured
  upload and download roots.

Transfer root restrictions apply only to the file-transfer interface.
Interactive shell access remains subject to the target account's
operating-system permissions.

The current remote transfer implementation expects common GNU/Linux tools on
the target. A future SFTP provider can replace those commands without changing
the browser protocol.

## Validation

Run the same shell checks as CI from a fresh checkout. They use temporary
files, simulated SSH commands and installer dry runs. No sudo, live SSH
connection or service account is needed.

```bash
for file in deploy/*.sh deploy/browser-ssh-broker deploy/browser-ssh-broker-client tests/*.sh; do
  bash -n "$file" || exit 1
done
for test in tests/*-test.sh; do "$test" || exit 1; done
```

After installation, check the running services separately.

```bash
sudo /usr/sbin/sshd -t -f /etc/browser-ssh-broker/sshd_config
systemctl is-active browser-ssh-broker browser-ssh-gateway
systemctl show browser-ssh-gateway -p User -p NoNewPrivileges -p FragmentPath
ss -ltn '( sport = :9999 or sport = :9998 or sport = :10022 )'
```

Confirm every listed address is loopback, including IPv4-mapped IPv6 output
such as `[::ffff:127.0.0.1]`; wildcard listeners are not acceptable. Active
units and listening sockets alone do not prove Access policy, target-key
isolation or end-to-end terminal behavior. Keep dated deployment evidence
outside this public repository; [Validation State](docs/current-state.md)
is a checklist, not an assertion that those checks just passed.

Browser acceptance should cover terminal resize, split/close, clipboard,
Korean IME, Ctrl/Cmd-click links, upload and one-time download behavior.

## Development Disclosure

This project was developed with substantial assistance from AI coding agents.
The maintainer directed the architecture and behavior, reviewed the resulting
changes, and validated them with automated tests and a live deployment. AI
assistance does not guarantee correctness or security; review the threat model,
configuration and code before using the project in a sensitive environment.

Maintainers preparing a release should also complete the
[Public Release Checklist](docs/public-release-checklist.md).
Contributions are accepted at the maintainer's discretion under the policy in
[CONTRIBUTING.md](CONTRIBUTING.md).

## License

The project is licensed under the [Apache License 2.0](LICENSE). Vendored
xterm.js components retain their own license notices under
`browser-ssh-gateway/src/main/resources/static/vendor/xterm/`. See
[Third-Party Notices](THIRD-PARTY-NOTICES.md) for bundled runtime dependencies
and external integrations. Exact origins and hashes for files committed under
`vendor/` are recorded in [Dependency Provenance](docs/dependency-provenance.md).

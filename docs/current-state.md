# Validation State

This repository intentionally contains no deployment-specific hostname,
Cloudflare account, Tunnel ID, email address, target username or internal IP.
Keep those values in the host's private operations repository.

Documentation review: 2026-12-08 KST. This page is a deployment-neutral
acceptance checklist, not a live service inventory or a new browser acceptance
result. The source defaults remain gateway `127.0.0.1:9999`, management
`127.0.0.1:9998`, and broker `127.0.0.1:10022`; confirm applied listeners and
unit settings independently on each deployment. See the
[gateway configuration](../browser-ssh-gateway/src/main/resources/application.yml),
[gateway unit](../deploy/browser-ssh-gateway.service), and
`broker/browser-ssh/deploy/browser-ssh-broker-sshd.conf` in the reviewed shared
`openstack-vm-ssh-relay` checkout.

Before release or deployment, verify:

- Maven tests and executable JAR packaging pass.
- Client protocol, hybrid policy, shared-checkout delegation and fresh gateway
  installation dry-run tests pass locally.
- The shared checkout's `broker/browser-ssh/tests/` policy, credential,
  configuration and installer dry-run tests pass.
- Shell scripts pass `bash -n`.
- Gateway, management and broker ports bind only to loopback.
- Gateway cannot read `/etc/browser-ssh-broker`.
- Broker target keys are root-owned, mode `0640`, and readable only by the broker group.
- Both SSH hops use `StrictHostKeyChecking=yes` with pinned host keys.
- Gateway has `NoNewPrivileges=true`.
- Cloudflare Access rejects identities outside the explicit allowlist.
- Terminal and upload/download browser acceptance tests pass.

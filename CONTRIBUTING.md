# Contributing

Contributions are reviewed at the maintainer's discretion. Submitting an issue
or pull request does not guarantee acceptance, a response or a support timeline.

For substantial changes, open an issue first and describe the intended behavior,
security impact and operational tradeoffs. Keep pull requests focused, include
tests for changed behavior and update the relevant documentation.

Run the following checks before submitting a pull request:

```bash
for file in deploy/*.sh deploy/browser-ssh-broker-client tests/*.sh; do bash -n "$file"; done
./tests/broker-client-test.sh
./tests/broker-client-hybrid-test.sh
./tests/shared-broker-test.sh
./tests/install-test.sh
mvn verify
```

Broker server changes belong in the reviewed `openstack-vm-ssh-relay` checkout
under `broker/browser-ssh/`, including its policy and installer tests. Set
`VM_SSH_RELAY_ROOT` when that checkout is not a sibling of this repository.
The old broker test commands here delegate to that checkout; this repository's
CI uses a local fixture to validate delegation without downloading it.

Do not include credentials, deployment hostnames, account identifiers, private
keys, Access tokens, JWTs, `known_hosts` files or production configuration.
Report security vulnerabilities through the private process in `SECURITY.md`,
not a public issue.

By submitting a contribution, you confirm that you have the right to provide it
under the Apache License 2.0. Section 5 of that license applies unless you
conspicuously state that the submission is not a contribution.

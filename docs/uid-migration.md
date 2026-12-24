# Service Account Migration

The default accounts are:

| Account | Default UID/GID | Purpose |
|---|---:|---|
| `browser-ssh` | `31002` | Web gateway and constrained broker client key |
| `browser-ssh-broker` | `31003` | Target registry and target private keys |

Inspect the host before installing or upgrading.

```bash
getent passwd browser-ssh browser-ssh-broker
getent group browser-ssh browser-ssh-broker
find /home/browser-ssh /var/lib/browser-ssh-broker \
  /etc/browser-ssh-gateway /etc/browser-ssh-broker \
  -xdev -printf '%U:%G %p\n' 2>/dev/null | sort -u
```

For a new account, choose unused IDs if the defaults are taken. For an existing
account, verify its owner and purpose first. The installers reject mismatched
IDs even in dry runs. Pass the account's current UID and primary GID as
`SERVICE_UID` and `SERVICE_GID` for the gateway or `BROKER_UID` and `BROKER_GID`
for the broker. Pass the same values immediately after `sudo` when applying.
An upgrade can keep the existing IDs.

Stop the gateway, broker and Tunnel before changing IDs. Update file ownership
while services are stopped, then verify every private key and environment file
before restarting. Never use a UID already mapped to a container volume or
database process.

Expected ownership:

```text
/etc/browser-ssh-gateway/browser-ssh.env   root:browser-ssh 0640
/etc/browser-ssh-gateway/broker-client-key root:browser-ssh 0640
/etc/browser-ssh-broker/                   root:browser-ssh-broker 0750
/etc/browser-ssh-broker/keys/<id>          root:browser-ssh-broker 0640
/etc/browser-ssh-broker/keys/<id>.pub      root:root 0644
```

After migration:

```bash
systemctl show browser-ssh-gateway browser-ssh-broker -p User -p Group
sudo -u browser-ssh test ! -r /etc/browser-ssh-broker/targets/default.conf
sudo -u browser-ssh-broker test -r /etc/browser-ssh-broker/targets/default.conf
```

# Installing Veesta Desk Server

This covers installing the server on a Linux host with systemd using the
management scripts in `veestadesk-server/deploy/linux/`, and running it
without systemd.

> **Test status.** The systemd units (`veestadesk-server/systemd/*.service`)
> pass `systemd-analyze verify`, but they could **not** be started under
> systemd in the build container, which has no systemd. The scripts' systemd
> paths (`systemctl enable/start/restart`, the rollback in `update.sh`) are
> therefore untested. The binaries themselves were run directly and tested
> (server smoke test 27/27, client↔server integration test 23/23), with the
> same `umask 077` and `-k _` the units use. Test on a staging host first.

## Requirements

- Linux x86-64 with systemd (for the service setup), root access.
- The three binaries: build them as in [BUILD_SERVER.md](BUILD_SERVER.md).
  The glibc build needs glibc ≥ 2.34; the static musl build runs on any
  x86-64 Linux.
- A public address (DNS name or IP) clients can reach.

## Ports

Open these in your firewall (the scripts do not touch firewall rules):

| Port | Protocol | Program | Use |
| --- | --- | --- | --- |
| 21115 | TCP | `veestadesk-hbbs` | NAT type test |
| 21116 | TCP **and UDP** | `veestadesk-hbbs` | ID registration, heartbeat, hole punching, connection requests |
| 21117 | TCP | `veestadesk-hbbr` | relay |
| 21118 | TCP | `veestadesk-hbbs` | WebSocket (web clients) |
| 21119 | TCP | `veestadesk-hbbr` | WebSocket relay |

In short: TCP 21115-21119 and UDP 21116. These follow from the ports in the
configuration: `veestadesk-hbbs` uses `HBBS_PORT` (TCP+UDP), `HBBS_PORT-1`
and `HBBS_PORT+2`; `veestadesk-hbbr` uses `HBBR_PORT` and `HBBR_PORT+2`.
Port 21114 (API) is not served by this server. 21118 and 21119 are only
needed for WebSocket clients.

Example with `ufw`:

```bash
sudo ufw allow 21115:21119/tcp
sudo ufw allow 21116/udp
```

## Install

From a server checkout with built binaries:

```bash
cd veestadesk-server
sudo deploy/linux/install.sh --bin-dir target/release
# static build instead:
# sudo deploy/linux/install.sh --bin-dir target/x86_64-unknown-linux-musl/release
```

Options of `install.sh`:

| Option | Meaning |
| --- | --- |
| `--bin-dir DIR` | directory holding `veestadesk-hbbs`, `veestadesk-hbbr`, `veestadesk-utils`. Without it the script looks for a `bin/` directory of a release layout (`<release>/bin` next to `deploy/`); in a source checkout there is none, so pass `--bin-dir`. |
| `--no-start` | install and enable, but do not start the services |

What it does:

1. Creates the system group and user `veestadesk` (home
   `/var/lib/veestadesk-server`, not created; shell `/usr/sbin/nologin`) if
   they do not exist.
2. Installs the binaries (mode 0755) to `/opt/veestadesk-server/bin/`, the
   management scripts to `/opt/veestadesk-server/deploy/`, the default
   configuration as `/opt/veestadesk-server/deploy/veestadesk-server.conf.default`,
   and `LICENSE`, `README.md`, `NOTICE.md` to `/opt/veestadesk-server/`.
3. Writes `/etc/veestadesk-server/veestadesk-server.conf` (mode 0640, owner
   `root:veestadesk`) **only if it does not exist**; an existing file is kept.
4. Creates `/var/lib/veestadesk-server` and `/var/log/veestadesk-server`
   (mode 0750, owner `veestadesk`).
5. Installs `veestadesk-hbbs.service` and `veestadesk-hbbr.service` to
   `/etc/systemd/system/`.
6. Prints both `--version` lines.
7. If systemd is running: `daemon-reload`, `enable`, and (unless
   `--no-start`) `restart` of both services, then prints their status and the
   server public key. If systemd is not running it says so and stops after
   installing the files.

`DESTDIR=/some/root` stages the installation into another root (no user is
created, nothing is started); `PREFIX`, `CONF_DIR`, `DATA_DIR`, `LOG_DIR`,
`BACKUP_DIR`, `UNIT_DIR`, `SVC_USER`, `SVC_GROUP` can be overridden in the
environment (defaults in `deploy/linux/common.sh`). The units have the default
paths written into them, so if you change the paths you must edit the units
too.

## Layout

| Path | Contents | Owner / mode |
| --- | --- | --- |
| `/opt/veestadesk-server/bin/` | `veestadesk-hbbs`, `veestadesk-hbbr`, `veestadesk-utils` (and `*.previous` after an update) | root, 0755 |
| `/opt/veestadesk-server/deploy/` | management scripts, `veestadesk-server.conf.default` | root, 0755 |
| `/etc/veestadesk-server/veestadesk-server.conf` | configuration (see [SERVER_CONFIGURATION.md](SERVER_CONFIGURATION.md)) | root:veestadesk, 0640 |
| `/var/lib/veestadesk-server/` | working directory of both services: `id_ed25519`, `id_ed25519.pub`, `db_v2.sqlite3` (peer database) | veestadesk, 0750 |
| `/var/log/veestadesk-server/` | `hbbs.log`, `hbbs.error`, `hbbr.log`, `hbbr.error` | veestadesk, 0750 |
| `/var/backups/veestadesk-server/` | archives written by `backup.sh` | root, 0700 |
| `/etc/systemd/system/veestadesk-hbbs.service`, `veestadesk-hbbr.service` | units | root, 0644 |

The service units run the programs as `veestadesk:veestadesk` with
`WorkingDirectory=/var/lib/veestadesk-server`, `UMask=0077`,
`StateDirectory`/`LogsDirectory` (mode 0750), `Restart=always`
(`RestartSec=10`), `LimitNOFILE=1000000`, and sandboxing
(`NoNewPrivileges`, `PrivateTmp`, `ProtectSystem=strict`, `ProtectHome`,
`ProtectKernelTunables`, `ProtectControlGroups`, `RestrictSUIDSGID`). Output
is appended to the log files above (not the journal).

`UMask=0077` matters: upstream server 1.1.16 creates the private key file
with the process umask, i.e. world-readable (0644) under the usual 0022.
With the unit's umask it is created 0600, and the data directory is 0750.
Upstream fixed this after 1.1.16, in a version not yet released.

## First start

With systemd, `install.sh` starts the services. Otherwise:

```bash
sudo /opt/veestadesk-server/deploy/start.sh
sudo /opt/veestadesk-server/deploy/status.sh
```

On its first start `veestadesk-hbbs` generates the Ed25519 key pair
`id_ed25519` / `id_ed25519.pub` in `/var/lib/veestadesk-server`.
`veestadesk-hbbr` runs in the same directory and uses the same key. If the
relay server should be announced under a different name or on another host,
set it now:

```bash
sudo /opt/veestadesk-server/deploy/configure.sh --relay relay.example.net
```

(With the default empty `RELAY_SERVERS`, clients use the ID server's address
with port 21117 for relaying.)

### Finding the public key

Clients need the **public** key. Any of these shows it:

```bash
sudo /opt/veestadesk-server/deploy/configure.sh --show
sudo cat /var/lib/veestadesk-server/id_ed25519.pub
sudo grep 'Key:' /var/log/veestadesk-server/hbbs.log
```

`configure.sh --show` prints the configuration values and a line like
`client settings:   ID server = <this host>   Key = <key>`. Enter the host
and the key in each client ([CLIENT_CONFIGURATION.md](CLIENT_CONFIGURATION.md)).
Never hand out `id_ed25519` (the private key).

### Checking from outside

From another machine (or the server, using its public address):

```bash
/opt/veestadesk-server/bin/veestadesk-utils doctor id.example.net
```

It resolves the name and tries TCP 21114-21119. Expect `ERROR` for 21114
(API, not provided by this server) and `OK` for the others. UDP 21116 is not
checked by `doctor`.

## Daily operation

All scripts are in `/opt/veestadesk-server/deploy/` and need root (except
`status.sh`, which shows less without it).

| Command | Effect |
| --- | --- |
| `start.sh`, `stop.sh`, `restart.sh` | `systemctl start/stop/restart` both units, then show status |
| `status.sh` | versions, `active`/`enabled` state of the units (or matching processes without systemd), listening sockets, public key |
| `logs.sh [-f] [-n LINES] [hbbs\|hbbr\|all]` | `tail` (or `tail -F` with `-f`) of the log files; default 100 lines of all |
| `configure.sh --show` / `configure.sh [options]` | show or change the configuration, then restart (see [SERVER_CONFIGURATION.md](SERVER_CONFIGURATION.md)) |
| `backup.sh [OUTPUT_DIR]` | archive configuration and data |
| `update.sh --bin-dir DIR` | replace the binaries |
| `uninstall.sh [--purge]` | remove the installation |

`start.sh`, `stop.sh` and `restart.sh` refuse to run when systemd is not
running.

## Backup

```bash
sudo /opt/veestadesk-server/deploy/backup.sh                 # to /var/backups/veestadesk-server
sudo /opt/veestadesk-server/deploy/backup.sh /root/backups   # elsewhere
```

Writes `veestadesk-server-backup-<UTC timestamp>.tar.gz` (created with umask
077) containing `etc/` (the configuration directory), `data/` (key pair and
database; `*.sqlite3` files are copied with `sqlite3 .backup` for a
consistent copy while running, or copied as-is if `sqlite3` is not
installed; WAL/SHM files are skipped) and `VERSION`. **The archive contains
the private key**; store it accordingly. Back up at least once after the
first start: if the key pair is lost, every client has to be given a new
key.

Restore (manual): stop the services, extract `etc/` into
`/etc/veestadesk-server/` and `data/` into `/var/lib/veestadesk-server/`, set
ownership to `veestadesk`, start the services.

```bash
sudo /opt/veestadesk-server/deploy/stop.sh
sudo tar -C /tmp -xzf veestadesk-server-backup-YYYYMMDD-HHMMSS.tar.gz
sudo cp -a /tmp/veestadesk-server-backup/etc/. /etc/veestadesk-server/
sudo cp -a /tmp/veestadesk-server-backup/data/. /var/lib/veestadesk-server/
sudo chown -R veestadesk:veestadesk /var/lib/veestadesk-server
sudo chown root:veestadesk /etc/veestadesk-server/veestadesk-server.conf
sudo /opt/veestadesk-server/deploy/start.sh
```

## Update

Build or obtain the new binaries, then run `update.sh` with `--bin-dir`
pointing at them:

```bash
sudo /opt/veestadesk-server/deploy/update.sh --bin-dir /path/to/new/veestadesk-server/target/release
```

It refuses if the server is not installed, a binary is missing, or
`--bin-dir` is the installed `bin/` itself (which is what it would pick
without `--bin-dir` when run from `/opt/veestadesk-server/deploy/`). Then it:

1. runs `backup.sh`;
2. stops the services (if systemd runs);
3. keeps each old binary as `<name>.previous` and installs the new one;
4. starts the services and, if they are not active after 3 seconds, restores
   the `.previous` binaries, starts again and exits with
   `update rolled back`.

Configuration, data, units and the management scripts are not changed. If a
new release changes the units or scripts, re-run `install.sh` from the new
tree (it keeps the existing configuration). The rollback path is untested
(no systemd here).

## Uninstall

```bash
sudo /opt/veestadesk-server/deploy/uninstall.sh            # keep config, keys, database, logs
sudo /opt/veestadesk-server/deploy/uninstall.sh --purge    # delete them and the veestadesk user
```

Disables and stops the units, removes them and `/opt/veestadesk-server`.
With `--purge` it also deletes `/etc/veestadesk-server`,
`/var/lib/veestadesk-server`, `/var/log/veestadesk-server` and the
`veestadesk` user. Backups in `/var/backups/veestadesk-server` are always
kept.

## Running without systemd

The binaries need nothing but a writable working directory. Run both in the
**same** directory (they share the key pair), with a restrictive umask so
the private key is not world-readable. This is how the smoke and integration
tests run them:

```bash
sudo install -d -m 0750 /srv/veestadesk-server
cd /srv/veestadesk-server
umask 077
/opt/veestadesk-server/bin/veestadesk-hbbs -r relay.example.net -k _ >> hbbs.log 2>&1 &
/opt/veestadesk-server/bin/veestadesk-hbbr -k _ >> hbbr.log 2>&1 &
cat id_ed25519.pub
```

Leave out `-r …` to let clients use the ID server's address for relaying.
`-k _` makes both servers accept only clients configured with this server's
public key (see [SERVER_CONFIGURATION.md](SERVER_CONFIGURATION.md)). Use a
process supervisor of your choice to restart them; `status.sh` falls back to
listing the processes when systemd is not running. Run them as an
unprivileged user; the default ports are above 1024, so no privileges are
needed.

## Not tested

- Starting, stopping, restarting, enabling and the update rollback under
  systemd (no systemd in the build container).
- The `veestadesk-server-*` Debian packages in `veestadesk-server/debian/`
  (not built).
- Distributions other than Ubuntu 24.04, other architectures, Windows.
- Containers: see [DOCKER_DEPLOYMENT.md](DOCKER_DEPLOYMENT.md).

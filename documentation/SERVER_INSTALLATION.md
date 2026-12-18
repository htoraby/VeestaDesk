# Installing Veesta Desk Server

This covers installing the server on a Linux host with systemd using the
management scripts in `veestadesk-server/deploy/linux/`, and running it
without systemd.

> **Test status.** The systemd units (`veestadesk-server/systemd/*.service`)
> pass `systemd-analyze verify`, but they could **not** be started under
> systemd in the build container, which has no systemd. The scripts' systemd
> paths (`systemctl enable/start/restart`, the rollback in `update.sh`) are
> therefore untested. The binaries themselves were run directly in the
> server smoke test and the client↔server integration test, with the same
> `umask 077` and `-k _` the units use (results: see
> `reports/TEST_REPORT.md`). Test on a staging host first.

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
| 21114 | TCP | `veestadesk-hbbs` | client update files (read-only HTTP, `/updates/`; see [SELF_UPDATE.md](SELF_UPDATE.md)) |
| 21115 | TCP | `veestadesk-hbbs` | NAT type test |
| 21116 | TCP **and UDP** | `veestadesk-hbbs` | ID registration, heartbeat, hole punching, connection requests |
| 21117 | TCP | `veestadesk-hbbr` | relay |
| 21118 | TCP | `veestadesk-hbbs` | WebSocket (web clients) |
| 21119 | TCP | `veestadesk-hbbr` | WebSocket relay |

In short: TCP 21114-21119 and UDP 21116. These follow from the ports in the
configuration: `veestadesk-hbbs` uses `HBBS_PORT` (TCP+UDP), `HBBS_PORT-1`,
`HBBS_PORT-2` (update files) and `HBBS_PORT+2`; `veestadesk-hbbr` uses
`HBBR_PORT` and `HBBR_PORT+2`. Port 21114 carries only the client update
files (since the server package of 2026-12-19); the upstream commercial
server's API, which also uses 21114, is **not** provided. If you turn the
update files off (`--updates-dir none`), 21114 need not be open. 21118 and
21119 are only needed for WebSocket clients.

Remember the hosting provider's own firewall (security group / cloud
firewall) as well as the one on the machine.

Example with `ufw`:

```bash
sudo ufw allow 21114:21119/tcp
sudo ufw allow 21116/udp
```

### Clients behind a restrictive firewall

What a client needs (from the code, not from a field test):

- **Direction.** Every connection to the server is opened by the client
  (outbound). Nothing has to be opened inbound on the client's side.
- **Ports.** TCP 21115 (NAT-type test), TCP and **UDP** 21116 (ID server),
  TCP 21117 (relay); TCP 21118/21119 only for WebSocket. Direct
  peer-to-peer sessions additionally rely on hole punching, which strict
  firewalls usually block; the session then goes through the relay.
- **Registration uses UDP.** A device that is to be *reached* registers with
  the ID server over UDP 21116; this open-source server accepts registration
  only over UDP (`handle_tcp` in `src/rendezvous_server.rs` has no
  `RegisterPeer` branch, and the client's own tooltip for the TCP-only
  options says "Veesta Desk server OSS doesn't include this feature").
  Connecting *to* other devices works over TCP 21116 and 21117.
- **No automatic port change.** The client uses exactly the port of the
  configured address (default 21116, NAT test at that port − 1, relay
  21117); it does not try other ports.

Options:

1. **Run the server on ports the firewall allows.** `veestadesk-hbbs -p N`
   (`HBBS_PORT`) also uses N−1 (TCP) and N+2 (TCP, WebSocket);
   `veestadesk-hbbr -p M` (`HBBR_PORT`) also uses M+2. Clients then enter
   `host:N` as ID server and `host:M` as relay server (or the ID server
   announces `-r host:M`). The stock client has `vd.veesta.net:21116` (and
   relay `vd.veesta.net:21117`) compiled in. DNS can move the company server
   to another machine without new clients, but not to other **ports**:
   changing the company server's ports means configuring clients or shipping
   a new build. Ports below 1024 need extra privileges; the systemd
   units run as the unprivileged user `veestadesk`.
2. **Force the relay** so no peer-to-peer traffic is attempted: per peer
   "Always connect via relay" in the peer card menu (option
   `force-always-relay`), an ID with `/r` appended, `veestadesk --connect ID
   --relay`, or `ALWAYS_USE_RELAY=Y` on the server for everyone. The client
   still needs the server ports above.
3. **TCP only / WebSocket / proxy** — present in the client, but see the
   warning below before using them with this server:
   - *Disable UDP* (option `disable-udp`): registration and signalling over
     TCP 21116. The desktop switch is shown only when the user has entered
     an ID server in Settings → Network (it is hidden while the built-in
     server is used); `sudo veestadesk --option disable-udp Y` sets it on an
     installed Linux client.
   - *Use WebSocket* (Settings → Network, option `allow-websocket`): all
     traffic goes over WebSocket and every session is relayed. For an IP
     address the client uses `ws://<ip>:21118` (ID) and `ws://<ip>:21119`
     (relay), i.e. ID/relay port + 2. For a DNS name it uses
     `ws://<host>/ws/id` and `ws://<host>/ws/relay` on port 80, behind a
     reverse proxy you run that forwards `/ws/id` to 21118 and `/ws/relay` to
     21119; it uses `wss://` (port 443) only when the client's **API server**
     setting starts with `https` (`check_ws()` in
     `libs/hbb_common/src/websocket.rs`). The option `websocket-port`
     changes that port for the client's own servers. Because the built-in
     server is now a DNS name (`vd.veesta.net`), a stock client with
     WebSocket turned on uses the `/ws/id` / `/ws/relay` form, which needs
     that reverse proxy on the company server (from upstream's `check_ws()`
     logic; not tested here).
   - *Proxy* (Settings → Network → "Socks5/Http(s) Proxy", stored as
     `socks` in `VeestaDesk2.toml`; `Config::set_socks` in
     `libs/hbb_common/src/config.rs`): `socks5://`, `http://` or `https://`
     proxies (`libs/hbb_common/src/proxy.rs`); with a proxy the client
     registers over TCP and relays every session (`Config::is_proxy()` in
     `src/rendezvous_mediator.rs` and `src/client.rs`).

> **Warning.** All three switch the client's registration to TCP, which this
> server does not support (see
> [SERVER_CONFIGURATION.md](SERVER_CONFIGURATION.md#change-id)), so a device
> using them cannot be reached by ID. Use options 1 and 2.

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
| `/var/lib/veestadesk-server/updates/` | client update files served on TCP 21114 (created by `publish-update.sh`; public, no secrets) | veestadesk |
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

The company server is the machine at `2.144.25.25`. Clients reach it **by
name**: every stock client has `vd.veesta.net:21116` (ID) and
`vd.veesta.net:21117` (relay) compiled in, together with the public key
`b5I8qg5T2rx64RjCTC1UKl2DN3gxIxDGg2k6K0arFis=`
([CLIENT_CONFIGURATION.md](CLIENT_CONFIGURATION.md#the-built-in-server)).
Deploy the server package to `2.144.25.25` as described above. On that
machine the key pair in `/var/lib/veestadesk-server` **must** be the one
matching this key, and it must be backed up: a reinstall that generates a
new pair makes every shipped client refuse the server.

> **DNS record required.** `vd.veesta.net` must be an **A record pointing at
> `2.144.25.25`**. The record was created on 2026-12-19 (a first check that
> day still got the domain's wildcard answer `62.210.16.61`, a web host; a
> later check returned `2.144.25.25`). Without the specific record, stock
> clients cannot reach the server. Verify with `dig +short vd.veesta.net`
> (expect `2.144.25.25`) and `veestadesk-utils doctor vd.veesta.net` (below). Keep the TTL moderate
> (for example 300-3600 s). Moving the server to another machine later then
> needs only a DNS change (same key pair, same ports), not new clients.
>
> If the server announces its relay with `-r` / `RELAY_SERVERS`, use the name
> (`vd.veesta.net:21117`) there too, so the announced relay follows the DNS
> record.

### Checking from outside

From another machine (or the server, using its public address):

```bash
/opt/veestadesk-server/bin/veestadesk-utils doctor id.example.net
```

It resolves the name and tries TCP 21114-21119. `doctor` still labels 21114
"API" (the upstream name); on this server that port carries the client update
files, so expect `OK` for all of them once 21114 is open in the firewall
(`ERROR` for 21114 if it is closed or `--updates-dir none` is set). UDP 21116
is not checked by `doctor`. To check the update files directly:
`curl http://vd.veesta.net:21114/updates/latest.json`.

## Daily operation

All scripts are in `/opt/veestadesk-server/deploy/` and need root (except
`status.sh`, which shows less without it).

| Command | Effect |
| --- | --- |
| `start.sh`, `stop.sh`, `restart.sh` | `systemctl start/stop/restart` both units, then show status |
| `status.sh` | versions, `active`/`enabled` state of the units (or matching processes without systemd), listening sockets, public key |
| `logs.sh [-f] [-n LINES] [hbbs\|hbbr\|all]` | `tail` (or `tail -F` with `-f`) of the log files; default 100 lines of all |
| `configure.sh --show` / `configure.sh [options]` | show or change the configuration, then restart (see [SERVER_CONFIGURATION.md](SERVER_CONFIGURATION.md)) |
| `backup.sh [--with-updates] [OUTPUT_DIR]` | archive configuration and data (client update files only with `--with-updates`) |
| `publish-update.sh BUNDLE\|URL`, `--list`, `--set-latest X.Y.Z`, `--remove X.Y.Z` | publish client update files ([SELF_UPDATE.md](SELF_UPDATE.md)) |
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
installed; WAL/SHM files are skipped) and `VERSION`. The client update files
in `data/updates/` are left out unless `--with-updates` is given (they can be
re-published from their bundles). **The archive contains
the private key**; store it accordingly. Back up at least once after the
first start: if the key pair is lost, every client has to be given a new
key — for the company server, whose key is compiled into the clients, that
means shipping new clients.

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
(no systemd here). The one-step script below does all of this, including
refreshing the scripts and units.

## Updating or migrating an existing server in one step

`scripts/release/server-upgrade.sh` (a copy is in
`artifacts/server/linux/server-upgrade.sh`) brings a production server to the
current Veesta Desk Server release in one command, **whatever runs there
now**, and keeps the server's **key pair** (shipped clients have its public
key compiled in) and its **peer database**. It is the recommended way to
update the company server `vd.veesta.net`.

> The build environment cannot open SSH connections to the server, so these
> commands are run **by the owner** on the server.

### What it detects

- an earlier **Veesta Desk Server** installation in `/opt/veestadesk-server`
  → *update* mode (runs the release's `deploy/update.sh`, then refreshes the
  management scripts in `/opt/veestadesk-server/deploy` and the unit files);
- an **upstream RustDesk server** (`hbbs`/`hbbr`) started by **systemd
  units**, in **Docker containers**, under **pm2**, or as **bare processes**
  → *migrate* mode: installs the package, carries the old server's options
  (ports, relay address, key setting, bandwidth limits, …) over to
  `/etc/veestadesk-server/veestadesk-server.conf`, stops the old server,
  copies its key pair and database to `/var/lib/veestadesk-server`, starts
  and checks the new services, and disables the old ones at boot. Nothing
  old is deleted or uninstalled;
- nothing at all → *fresh install*, which creates a **new** key pair that
  shipped clients reject; it asks you to type `FRESH` first.

**Key check.** Before changing anything it reads the public key of the key
pair it would carry over and **refuses** if that is not the key compiled into
the clients (`b5I8qg5T2rx64RjCTC1UKl2DN3gxIxDGg2k6K0arFis=`), or if no key
pair is found. It never prints the private key.

It needs systemd on the server and refuses processes run by supervisors it
does not handle (supervisord, runit, s6, monit, Podman, Kubernetes, LXC). It
does not touch firewalls, other services or the network configuration —
**open TCP 21114** yourself for the client update files (see
[Ports](#ports)).

### Running it

On the server (as a user with `sudo`):

```bash
curl -fLO https://github.com/htoraby/VeestaDesk/raw/<branch>/scripts/release/server-upgrade.sh
sudo bash server-upgrade.sh --dry-run    # shows what it found and the numbered plan; changes nothing
sudo bash server-upgrade.sh              # does it; asks you to type "yes" first
```

`<branch>` is the branch of `htoraby/VeestaDesk` that holds the release (the
script downloads the server archive from the same place by default and
checks its SHA-256 against `artifacts/SHA256SUMS`). Read the `--dry-run`
plan before the real run.

| Option | Meaning |
| --- | --- |
| `--dry-run` | detect and print the plan, change nothing |
| `--yes` | do not ask for confirmation |
| `--tarball FILE` | use this `veestadesk-server-<ver>-linux-x86_64.tar.gz` instead of downloading (default: such a file next to the script or in the current directory) |
| `--expected-key KEY` | public key the carried-over key pair must have (default: the one compiled into the clients) |
| `--force-key` | continue although the key differs (clients will then **not** accept the server) |
| `--keep-old-enabled` | stop the old server but do not disable it at boot (it would compete for the ports after a reboot) |
| `--allow-fresh` | allow a fresh install with a new key pair without asking |
| `--help` | show the usage |

### Backup, log and rollback

- **Backup** (migration): `/root/veestadesk-server-upgrade-<timestamp>/`,
  mode 0700: key pair, database, old command lines and environment, old unit
  files or `docker inspect` output. **It contains the private key**; keep it
  secret. In update mode `deploy/update.sh` also writes its usual backup to
  `/var/backups/veestadesk-server`.
- **Log:** `/var/log/veestadesk-server-upgrade-<timestamp>.log` (no secrets).
- **Automatic rollback:** if anything fails after the old server was
  stopped, the new services are stopped and disabled and **exactly what was
  stopped is started again** (units, containers, pm2 processes, bare
  processes), with their boot settings restored. The new package stays
  installed but disabled.
- At the end it prints a summary and the commands to roll back **by hand**.

### What it cannot do

- **Docker Compose projects** and starts from **`/etc/rc.local` or cron**
  are only **warned about**: the script stops the containers / processes and
  disables Docker restart policies, but `docker compose up` in that project,
  or the rc.local/cron entry, would start the old server again. Remove or
  edit those yourself after a successful upgrade.
- Options of the old server it does not know are listed as "NOT carried
  over" in the plan.
- It does not publish client updates; do that afterwards with
  `publish-update.sh` ([SELF_UPDATE.md](SELF_UPDATE.md)).

**Test status:** the script is exercised by `scripts/test/test-server-upgrade.sh`
in a staged root on the build machine, without systemd (so the
`systemctl` steps, `deploy/start.sh` after the switch and pm2 are not
exercised there). Results: [`reports/TEST_REPORT.md`](../reports/TEST_REPORT.md).
Its first run on the real server is the first run with systemd; use
`--dry-run` first.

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
  systemd (no systemd in the build container); the same applies to the
  systemd parts of `server-upgrade.sh`.
- The `veestadesk-server-*` Debian packages in `veestadesk-server/debian/`
  (not built).
- Distributions other than Ubuntu 24.04, other architectures, Windows.
- Containers: see [DOCKER_DEPLOYMENT.md](DOCKER_DEPLOYMENT.md).

# Troubleshooting

The first part lists problems that were actually met while building and
testing Veesta Desk in this workspace, with the fix that worked. The second
part covers operational problems that follow from how the code behaves.

## Build problems met during the work

### vcpkg cannot download GitHub source archives (HTTP 403)

**Symptom:** `prepare-vcpkg.sh` / `vcpkg install` fails downloading
`https://github.com/<owner>/<repo>/archive/<ref>.tar.gz` with HTTP 403,
although `git clone` from GitHub works.

**Cause:** the build environment blocks GitHub's auto-generated archive
downloads.

**Fix:** `scripts/setup/prepare-vcpkg.sh` sets
`X_VCPKG_ASSET_SOURCES="clear;x-script,…/scripts/setup/vcpkg-asset-fetch.sh {url} {sha512} {dst}"`
(unless you set it yourself). The helper first tries the normal download and
otherwise recreates the tarball from a shallow `git fetch` with
`git archive --prefix=<repo>-<ref>/ | gzip -n`, which reproduces GitHub's
archive byte for byte. vcpkg still verifies the port's SHA-512, so a wrong
reconstruction is rejected (`could not reproduce … (sha512 mismatch)`). The
top-level directory name must match the repository's canonical spelling: for
`ffmpeg/ffmpeg` GitHub uses `FFmpeg`, which the script special-cases. If
another port fails with a SHA-512 mismatch, check the casing of its
repository name first.

### vcpkg requires a newer CMake

**Symptom:** vcpkg at the pinned commit (2026.07.29) fails because CMake is
too old.

**Cause:** it needs CMake ≥ 4.3; Ubuntu 24.04 ships 3.28.

**Fix:** `prepare-vcpkg.sh` installs CMake 4.3.0 privately into
`toolchains/cmake-4.3.0` (Python venv + `cmake` wheel) and puts it first on
`PATH` for vcpkg only. The system CMake is untouched.

### `cargo build --locked` fails after a package rename

**Symptom:** after renaming a Cargo package, `cargo build --locked` stops
with an error saying the lock file needs to be updated.

**Fix:**

```bash
cargo update --workspace --offline
```

This only rewrites the workspace's own package entries in `Cargo.lock`; no
dependency versions change. Commit the updated lock file.

### Server tree shows `db_v2.sqlite3` as modified after building

**Cause:** compiling `sqlx` touches the tracked sample database.

**Fix:** `git checkout -- db_v2.sqlite3`. `scripts/build/build-server.sh`
and `scripts/test/run-server-tests.sh` do this automatically.

### Submodule update fails with "transport 'file' not allowed"

**Cause:** the `libs/hbb_common` submodule URL is the relative
`../hbb_common`. Locally that resolves to the sibling repository, and recent
git refuses local file transport for submodules by default.

**Fix:**

```bash
git -c protocol.file.allow=always submodule update --init --recursive
```

or `scripts/setup/init-submodules.sh [REPO_DIR …]`, which does exactly that.

### Wrong Rust version

The client is built with Rust **1.75.0** (upstream's pin), the server with
**1.90.0**. The scripts select them explicitly (`RUSTUP_TOOLCHAIN` for the
client, `cargo +1.90.0` for the server). When building by hand, do the same;
the default toolchain is not used.

### Running the Flutter client headless

To run the client without a physical display (tests, CI), use a virtual X
server, software OpenGL and a private D-Bus session:

```bash
Xvfb :91 -screen 0 1024x768x24 -nolisten tcp &
DISPLAY=:91 LIBGL_ALWAYS_SOFTWARE=1 dbus-run-session -- veestadesk
```

The integration test starts both its clients this way (`veestadesk --server`
for the host, `veestadesk --connect …` for the controller).

### `ls: cannot read symbolic link '/proc/1/exe'` when installing the `.deb`

**Cause:** the package's `postinst` looks at PID 1 to decide whether to set
up the systemd service. In a container without systemd (or where `/proc/1/exe`
is not readable) the lookup fails.

**Effect:** harmless. The package is installed, `/usr/bin/veestadesk` is
created, and the service setup is skipped. Start the service process yourself
if you need it (`veestadesk --server` as in the integration test).

## Connection problems

### "Key mismatch" in the client

The key configured in the client (Settings → Network → Key, or
`--option key`, or the compiled-in `VEESTADESK_SERVER_PUBLIC_KEY`) is not the
server's `id_ed25519.pub`. The ID server logs `Authentication failed ...
invalid key`.

Fix: copy the exact contents of the server's `id_ed25519.pub`
(`configure.sh --show` prints it) into the client. Common causes:

- the user set an ID server but no key: with no key configured the
  compiled-in one is used, and a stock build compiles in the **company
  server's** key (`b5I8qg5T…`), so any other server refuses it;
- the company server was reinstalled with a new key pair, so its key no
  longer matches the one compiled into the clients (restore `id_ed25519`
  from the backup);
- the server's key pair was regenerated (data directory lost, or the server
  started in a different working directory, which creates a new pair there);
- a stray space or a truncated key from copy and paste.

### "No server configured. Set your ID server in the network settings."

Neither the user nor the build provided an ID server. A stock build has the
company server compiled in, so this only happens with a build made with
`VEESTADESK_ID_SERVER` set to the empty string. The client stays
idle on purpose (log: `No ID server is configured; not registering.`).
Configure one ([CLIENT_CONFIGURATION.md](CLIENT_CONFIGURATION.md)) or build
without emptying the variables.

### "Not yet supported by the server" when changing the ID

The ID server does not implement Change ID: an upstream open-source server or
a Veesta Desk Server older than 2026-12-18. Update the server
([SERVER_CONFIGURATION.md](SERVER_CONFIGURATION.md#change-id)). Other
answers: "Not available" (ID taken), "Invalid format" (must match
`^[a-zA-Z][\w-]{5,15}$`), "Too frequent" (wait and retry), "Unknown error"
(the server refused: the request did not come from the device's registered
address with its machine UUID).

### Account / Login is missing from the settings

Expected: the account pages appear only when an API server is compiled in
or entered in Settings → Network → API Server. Veesta Desk Server has no
account service ([CLIENT_CONFIGURATION.md](CLIENT_CONFIGURATION.md#account-pages)).

### Relayed sessions fail when testing on one machine over 127.0.0.1

**Cause:** `veestadesk-hbbr` treats every TCP connection from 127.0.0.1 as
its local admin console and never as a client. The ID server does the same
on its NAT-test port (21115).

**Fix:** use the machine's real (non-loopback) address for the ID and relay
server, also for local tests. The integration test picks the address of the
default route for this reason. In production, never announce `127.0.0.1` as
relay (`RELAY_SERVERS`).

### Two clients on the same machine get the same ID

**Cause:** the ID is derived from the MAC address, so two client instances
on one machine end up with the same ID.

**Fix (tests):** give the second instance its own ID before starting it:

```toml
# ~/.config/veestadesk/VeestaDesk.toml of the second user
id = '700800900'
```

### Clients cannot register, or connections time out

1. From the client's network, check the TCP ports:
   `veestadesk-utils doctor id.example.net`. 21115-21119 should be `OK`;
   21114 (client update files; `doctor` calls it "API") is `OK` when it is
   open and not turned off with `--updates-dir none`, and is not needed for
   connections. `doctor` does not test UDP: make sure **UDP 21116** is open
   too.
2. On the server: `sudo /opt/veestadesk-server/deploy/status.sh` (services
   active, sockets listening) and `logs.sh -n 200`.
3. If the ID server runs on a port other than 21116, clients must use
   `host:port`. For clients behind a restrictive firewall see
   [SERVER_INSTALLATION.md](SERVER_INSTALLATION.md#clients-behind-a-restrictive-firewall).
4. Direct connections need hole punching; behind strict NATs sessions go
   through the relay. If relayed sessions fail, check that the relay address
   the clients use is reachable (see the order in
   [SERVER_CONFIGURATION.md](SERVER_CONFIGURATION.md#relay-configuration)),
   that 21117 is open, and that the relay runs with the same key as the ID
   server (`Key:` lines in `hbbs.log` and `hbbr.log` must be identical).

### Stock clients cannot reach the company server (`vd.veesta.net`)

**Cause:** the built-in server is a host name, `vd.veesta.net`, and must
resolve to the server machine `2.144.25.25`. The domain also has a wildcard
record that sends every other name under `veesta.net` to `62.210.16.61`, a
web host; if the specific record is missing (as it was at first on
2026-12-19) or has not reached the client's resolver yet, clients contact
the wrong machine.

**Fix:** create a specific DNS **A record** `vd.veesta.net` → `2.144.25.25`
(moderate TTL), then check from a client network with
`dig +short vd.veesta.net` (expect `2.144.25.25`) and
`veestadesk-utils doctor vd.veesta.net`. No new client build is needed; see
[SERVER_INSTALLATION.md](SERVER_INSTALLATION.md).

### Client was configured but still shows no ID / does not connect

`--option …` and `--password …` act on the running service process through
IPC (`/tmp/VeestaDesk-<uid>/`). If no service process is running, start it
(systemd: `systemctl start veestadesk`; otherwise `veestadesk --server` as in
the integration test) and repeat the command.

### Clients do not offer a new version / the update fails

See the troubleshooting table in [SELF_UPDATE.md](SELF_UPDATE.md#9-troubleshooting).
The quickest check, from the client's network:
`curl http://vd.veesta.net:21114/updates/latest.json` must return
`{"url":"http://vd.veesta.net:21114/updates/releases/tag/X.Y.Z"}` with a
version higher than the client's. Clients of 1.5.5 and older never check
for updates and must be upgraded by hand once.

## Command-line messages

| Message | Meaning |
| --- | --- |
| `Installation and administrative privileges required!` | `--option`, `--password`, `--set-id`, `--config` need an installed client (executable under `/usr`) **and** root. Use `sudo` with the installed `/usr/bin/veestadesk`, not a build-tree binary. |
| `Settings are disabled!` | the build disabled changing settings from the command line |
| `Changing permanent password is disabled!` / `Changing ID is disabled!` | disabled by built-in options of this build |

## Server problems

| Symptom | Cause and fix |
| --- | --- |
| `install.sh`: `release binaries not found; pass --bin-dir DIR` | run from a source checkout: `sudo deploy/linux/install.sh --bin-dir target/release` |
| `update.sh`: `--bin-dir is the installed directory itself` | run without `--bin-dir` from `/opt/veestadesk-server/deploy/`, it finds the installed `bin/`; pass the directory of the **new** binaries |
| `systemd is not running on this host; start the binaries manually` | `start.sh`/`stop.sh`/`restart.sh` need systemd. See "Running without systemd" in [SERVER_INSTALLATION.md](SERVER_INSTALLATION.md). |
| `logs.sh`: `no log files in /var/log/veestadesk-server yet` | services never started, or you are not root |
| `Fatal error: malformed private key in id_ed25519.` | the private key file is damaged; restore it from a backup (a new pair means re-keying all clients) |
| `id_ed25519` is world-readable (0644) | the server was started outside the units without `umask 077`; upstream 1.1.16 uses the process umask. `chmod 600 id_ed25519`, and run with `umask 077` (the units set `UMask=0077`). |
| A port is already in use | another instance (or a test) is running. The smoke and integration tests use the default ports; stop the service before running them. |
| `version 'GLIBC_2.34' not found` (server) or `GLIBC_2.38` (client) | the binary is newer than the system's glibc. For the server use the static musl build; the client needs a distribution at least as new as Ubuntu 24.04 ([BUILD_LINUX.md](BUILD_LINUX.md#glibc-compatibility)). |
| Clients without the key can connect | `KEY` is empty in `veestadesk-server.conf` (no check). Set it to `_` and restart. |
| `hbbs.log`: `update files: not served, cannot listen on tcp :21114: …` | another program uses TCP 21114 (for example a leftover web server or the commercial upstream server's API). Free the port and restart, or set `--updates-dir none` in `HBBS_EXTRA_ARGS`. The ID server keeps running either way. |
| `curl …:21114/updates/latest.json` gives 404 | no release published yet (or published with `--keep-latest`): `sudo /opt/veestadesk-server/deploy/publish-update.sh --list` |
| `publish-update.sh` refuses a bundle | the bundle failed a check (links, `..`, missing `veestadesk-update.json`/`.sig`, `latest.json` naming a release that is not there) or the version is already published (use a higher version, or `--replace`). Rebuild it with `scripts/release/make-update-bundle.sh`. |
| `server-upgrade.sh`: `the key pair to carry over has public key …, but the expected key is …` / `no usable key pair (id_ed25519) was found` | the server's key pair is not the one compiled into the clients; nothing was changed. Find the right `id_ed25519` (backups) before continuing; `--force-key` only if you really ship clients with the other key. |
| `server-upgrade.sh`: `systemd is not running on this host` / a process "supervised by …" or "runs in a container runtime this script does not handle" | the script needs systemd and handles only systemd units, Docker, pm2 and plain processes; migrate by hand ([SERVER_INSTALLATION.md](SERVER_INSTALLATION.md)). |
| `server-upgrade.sh`: `THE UPGRADE FAILED AND WAS ROLLED BACK` | the old server was restarted; read the log named in the message (`/var/log/veestadesk-server-upgrade-<timestamp>.log`) and the backup in `/root/veestadesk-server-upgrade-<timestamp>/`. |

## Test scripts

| Message | Fix |
| --- | --- |
| `server binaries not found (build first: scripts/build/build-server.sh)` | build the server, or point `VEESTA_SERVER_BIN` at a directory with the three binaries |
| `run as root` (integration test) | `sudo scripts/test/integration-test.sh` |
| `missing tool: …` | install the test tools (`scripts/setup/install-system-deps.sh`: Xvfb, xdotool, ImageMagick, dbus, util-linux `setpriv`, iproute2 `ss`) |
| `no non-loopback IPv4 address found` | the machine needs a non-loopback IPv4 address (see the relay loopback note above) |
| `a Veesta Desk service is already running on this machine; refusing to interfere` | stop the running `veestadesk --server`/`--service` first |
| `veestadesk is not installed and no .deb was found` | build the client or pass `--deb FILE` |
| `--bundle FILE (made by scripts/release/make-update-bundle.sh) is required` (`update-e2e-test.sh`) | make a signed bundle for a version higher than the client's first; the test also needs root, `unshare`, `ip`, Xvfb, xdotool, ImageMagick, dbus-run-session and curl |

Use `--keep` to keep the test's working directory (`/tmp/veesta-it`) for
inspection; logs and screenshots of each run are in
`reports/evidence/integration/`.

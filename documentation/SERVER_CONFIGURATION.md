# Server configuration

This describes every setting of Veesta Desk Server: the configuration file
used by the systemd units, the command-line options of `veestadesk-hbbs` and
`veestadesk-hbbr`, environment variables, the key pair, relay settings, and
the `veestadesk-utils` tool. Option descriptions are taken from the programs'
`--help` and from the source (`src/main.rs`, `src/hbbr.rs`,
`src/common.rs`, `src/rendezvous_server.rs`, `src/relay_server.rs`,
`src/peer.rs`, `src/database.rs`, `src/utils.rs`). The behaviour is that of
upstream RustDesk Server 1.1.16 except for names, the version check and
[Change ID](#change-id), which Veesta Desk Server implements and upstream's
open-source server does not.

## `/etc/veestadesk-server/veestadesk-server.conf`

The file is read by both units through `EnvironmentFile=` (systemd syntax:
`NAME=value`, no quotes needed, no shell expansion). The units also set the
same defaults with `Environment=`, so a missing file means default settings.
Apply changes with `/opt/veestadesk-server/deploy/restart.sh`, or use
`configure.sh`, which edits the file and restarts.

| Setting | Default | Passed as | Meaning |
| --- | --- | --- | --- |
| `HBBS_PORT` | `21116` | `veestadesk-hbbs -p ${HBBS_PORT}` | main TCP/UDP port of the ID server. It also listens on `HBBS_PORT-1` (TCP, NAT test), `HBBS_PORT+2` (TCP, WebSocket) and `HBBS_PORT-2` (TCP, client update files, 21114 by default). |
| `HBBR_PORT` | `21117` | `veestadesk-hbbr -p ${HBBR_PORT}` | TCP port of the relay. It also listens on `HBBR_PORT+2` (WebSocket). |
| `RELAY_SERVERS` | empty | `veestadesk-hbbs -r ${RELAY_SERVERS}` | relay server(s) the ID server announces to clients, comma separated, `host` or `host:port`. Empty: clients relay through the ID server's host on port 21116+1 = 21117. |
| `KEY` | `_` | `-k ${KEY}` for **both** programs | access key; see [Key enforcement](#key-enforcement). Do not leave it empty: that disables the check. |
| `HBBS_EXTRA_ARGS` | empty | appended to the `veestadesk-hbbs` command line | any other option below, e.g. `--mask 192.168.0.0/16`, or `--updates-dir none` to stop serving client update files |
| `HBBR_EXTRA_ARGS` | empty | appended to the `veestadesk-hbbr` command line | |

Resulting commands (from the units):

```
/opt/veestadesk-server/bin/veestadesk-hbbs -p ${HBBS_PORT} -k ${KEY} -r ${RELAY_SERVERS} $HBBS_EXTRA_ARGS
/opt/veestadesk-server/bin/veestadesk-hbbr -p ${HBBR_PORT} -k ${KEY} $HBBR_EXTRA_ARGS
```

`$…_EXTRA_ARGS` (without braces) is split at whitespace by systemd.

Because the file is an environment file, every variable in it is placed in
the environment of both programs. That is also how to set the environment
variables listed [below](#environment-variables) for a systemd installation,
e.g. add `ALWAYS_USE_RELAY=Y` or `LIMIT_SPEED=16`. (Derived from systemd's
`EnvironmentFile` semantics and the source; not tested under systemd here.)

If you change a port, clients must use `host:port`: an ID server not on 21116
must be entered as `id.example.net:PORT`, and a relay not on the ID server's
port + 1 must be announced with `RELAY_SERVERS=host:port` or set in the
client.

### `configure.sh`

```bash
/opt/veestadesk-server/deploy/configure.sh --show       # or with no arguments
sudo /opt/veestadesk-server/deploy/configure.sh [--relay HOST[:PORT][,HOST...]] \
     [--hbbs-port N] [--hbbr-port N] [--key _|STRING] \
     [--hbbs-args "..."] [--hbbr-args "..."] [--no-restart]
```

| Option | Sets |
| --- | --- |
| `--relay VALUE` | `RELAY_SERVERS` |
| `--hbbs-port N` | `HBBS_PORT` (3-65533) |
| `--hbbr-port N` | `HBBR_PORT` (3-65533) |
| `--key VALUE` | `KEY` (refuses an empty value) |
| `--hbbs-args "..."` | `HBBS_EXTRA_ARGS` |
| `--hbbr-args "..."` | `HBBR_EXTRA_ARGS` |
| `--no-restart` | do not restart the services afterwards |

It replaces the line in place (or appends it), prints the new configuration
and the public key, and restarts both services if systemd runs. `--show`
works without root if the file is readable, but the public key in
`/var/lib/veestadesk-server` (mode 0750) is only readable by root or the
`veestadesk` user.

## `veestadesk-hbbs` options

```
-c, --config <FILE>                   Sets a custom config file
-k, --key <KEY>                       Only allow the client with the same key
    --mask <MASK>                     Determine if the connection comes from LAN, e.g. 192.168.0.0/16
-p, --port <NUMBER(default=21116)>    Sets the listening port
-r, --relay-servers <HOST>            Sets the default relay servers, separated by comma
-R, --rendezvous-servers <HOSTS>      Sets rendezvous servers, separated by comma
-M, --rmem <NUMBER(default=0)>        Sets UDP recv buffer size, set system rmem_max first
-s, --serial <NUMBER(default=0)>      Sets configure update serial number
-u, --software-url <URL>              Sets download url of Veesta Desk software of newest version
    --updates-dir <DIR(default=updates)>  Serves the client update files in DIR over HTTP on TCP port PORT-2 (21114 by default), read-only; none disables it
-h, --help / -V, --version
```

| Option | Notes |
| --- | --- |
| `-p` | main port; must be ≥ 3. Also opens `p-1`, `p+2` and (unless `--updates-dir none`) `p-2`. |
| `-k` | see [Key enforcement](#key-enforcement). Default when not given: `-` (enforce the generated key). |
| `-r` | relay servers announced to clients. Each entry is checked by resolving it at start; unresolvable entries are dropped (`Invalid relay-servers …` in the log). The accepted list is logged as `relay-servers=[...]`. With several entries, each relay request gets the next one in rotation (`get_relay_server()` in `src/rendezvous_server.rs`). |
| `--mask` | an IPv4 network (CIDR). Clients inside it are treated as LAN, which changes how direct/relayed connections are chosen. When set, the server's local IP is taken from `LOCAL-IP` or detected. |
| `-R` | other rendezvous servers, for setups with several ID servers. |
| `-s` | serial number of the rendezvous-server configuration pushed to clients. |
| `-u` | URL of the newest client download; the server derives a version from it and tells clients. |
| `-M` | UDP receive buffer in bytes; raise `net.core.rmem_max` first (e.g. `sudo sysctl -w net.core.rmem_max=52428800`). |
| `--updates-dir` | directory of the client update files, served read-only over plain HTTP at `http://<server>:<p-2>/updates/` (21114 by default). Default `updates`, relative to the working directory, i.e. `/var/lib/veestadesk-server/updates` for the packaged install; also settable as `updates-dir=` in `.env`/`-c`. `none` (or empty) turns the listener off; in the packaged install put `--updates-dir none` into `HBBS_EXTRA_ARGS`. The listener starts even if the directory does not exist yet; if the port is taken it logs a warning and the ID server keeps running. Only `GET`/`HEAD` below `/updates/`, no directory listings, no hidden files, nothing outside the directory. Publish files with `deploy/publish-update.sh`; see [SELF_UPDATE.md](SELF_UPDATE.md) and the server README, section "Client update files". |
| `-c FILE` | INI file without sections, `name=value` per line, using the long option names (e.g. `relay-servers=relay.example.net`). |

How `veestadesk-hbbs` resolves settings (`init_args` in `src/common.rs`): it
reads `./.env` from its working directory, then the `-c` file, then the
command line; each value is stored in an environment variable named after
the option in upper case with `_` replaced by `-` (`relay-servers` →
`RELAY-SERVERS`, `key` → `KEY`, `port` → `PORT`). Later sources win, so the
command line overrides both files, and an option not given anywhere falls
back to an inherited environment variable of that name (e.g. `KEY`). The
same name transformation is applied to the keys in `.env` and the `-c` file,
so those files can only set **options**; variables such as
`ALWAYS_USE_RELAY` or `DB_URL` must come from the real process environment
(for systemd: the configuration file).

The working directory holds the key pair and the database, so always start
the program from the directory you want them in (the units use
`/var/lib/veestadesk-server`).

## `veestadesk-hbbr` options

```
-k, --key <KEY>                       Only allow the client with the same key
-p, --port <NUMBER(default=21117)>    Sets the listening port
-h, --help / -V, --version
```

- `-p`: relay port; it also opens `p+2` (WebSocket). Without `-p`, an
  environment variable `PORT` makes the port `PORT+1`; otherwise 21117.
- `-k`: see below. Without `-k` the environment variable `KEY` is used;
  without either, the relay does **not** check keys.
- `veestadesk-hbbr` also reads `./.env`, but sets its keys as environment
  variables **unchanged**, so `.env` can hold the relay variables below.
- `blacklist.txt` and `blocklist.txt` in the working directory, one IP per
  line, are read at start: connections from a **blocklisted** IP are refused
  (and running sessions from it are dropped); sessions from a
  **blacklisted** IP are limited to `LIMIT_SPEED`.

## Environment variables

| Variable | Program | Default | Meaning |
| --- | --- | --- | --- |
| `RUST_LOG` | both | `info` | log level / filter (`error`, `warn`, `info`, `debug`, …) |
| `ALWAYS_USE_RELAY` | hbbs | not set | `Y` (any case): never broker direct connections, always relay |
| `DB_URL` | hbbs | `./db_v2.sqlite3` | path of the SQLite peer database (created if missing) |
| `MAX_DATABASE_CONNECTIONS` | hbbs | `1` | size of the database connection pool |
| `TEST_HBBS` | hbbs | listener address | address for the server's own start-up self-test; `no` disables it |
| `LOCAL-IP` | hbbs | detected | local IP used with `--mask` (hyphenated name: settable through `.env` or `-c` as `local-ip=`) |
| `KEY`, `PORT`, `RELAY-SERVERS`, … | hbbs | — | option values, see above |
| `LIMIT_SPEED` | hbbr | `32` | Mb/s limit for blacklisted or downgraded sessions |
| `TOTAL_BANDWIDTH` | hbbr | `1024` | Mb/s total relay bandwidth |
| `SINGLE_BANDWIDTH` | hbbr | `128` | Mb/s per relayed session |
| `DOWNGRADE_THRESHOLD` | hbbr | `0.66` | traffic threshold above which a long session is downgraded to `LIMIT_SPEED` |
| `DOWNGRADE_START_CHECK` | hbbr | `1800` | seconds after which the downgrade check starts |
| `KEY` | hbbr | — | key when `-k` is not given |
| `PORT` | hbbr | — | when `-p` is not given, listen on `PORT+1` |

The relay logs the effective values at start (`LIMIT_SPEED: 32Mb/s`, …).
Non-positive or unparsable values are ignored.

## The key pair

On start, when the key option is `_`, `-` or empty, `veestadesk-hbbs` loads
`id_ed25519` from its working directory, or, if the file does not exist,
generates a new Ed25519 pair and writes:

| File | Contents |
| --- | --- |
| `id_ed25519` | private key (base64, 64 bytes). Secret. Mode 0600 under the units' `UMask=0077`. |
| `id_ed25519.pub` | public key (base64, 32 bytes). Give this to clients. |

Generated public keys never contain `/` or `:`. The server logs
`Private/public key written to id_ed25519/id_ed25519.pub` (first start) or
`Private key comes from id_ed25519`, and, when the key is enforced,
`Key: <public key>`. A file with the wrong length stops the server with
`Fatal error: malformed private key in id_ed25519.`

The ID server signs each client's public key with this private key; clients
configured with the matching public key verify that signature. This is what
the "Key" in the client protects against: talking to a different server
pretending to be yours.

`veestadesk-hbbr` with `-k _` reads the same files from its own working
directory (the units share `/var/lib/veestadesk-server`). If they are not
there yet it waits 300 ms and then generates a pair itself. Check that
`Key:` in `hbbs.log` and `hbbr.log` is identical after the first start.

Back the private key up (`backup.sh`). This matters more since 2026-12-18:
the public key of the company server (the machine at `2.144.25.25`, which
clients reach as `vd.veesta.net`) is compiled into every client ([CLIENT_CONFIGURATION.md](CLIENT_CONFIGURATION.md#the-built-in-server)).
If that server's `id_ed25519` is lost and the server is reinstalled with a
new pair, every shipped client rejects it until users enter the new key or
install a new build. To change keys, stop the services, move both files
away, start again (a new pair is generated), and give every client the new
public key. Clients with the old key stop working.

Several ID servers compiled into one client (`VEESTADESK_ID_SERVER_2`,
`_3`) must all run with the **same** key pair: copy `id_ed25519` and
`id_ed25519.pub` to each. Each keeps its own peer database.

You can also create a pair yourself with `veestadesk-utils genkeypair` and
write the two base64 strings into `id_ed25519` and `id_ed25519.pub`
(owner `veestadesk`, mode 0600 for the private key) before the first start.

## Key enforcement

The `-k` value (`KEY` in the configuration file):

| Value | `veestadesk-hbbs` | `veestadesk-hbbr` |
| --- | --- | --- |
| `_` or `-` (default `_`) | uses/generates `id_ed25519` and accepts only clients whose configured key equals the public key | uses the same public key and relays only for clients presenting it |
| base64 of a 64-byte Ed25519 private key | uses it as the key pair, enforces its public half | enforces its public half |
| any other non-empty string | accepts only clients configured with exactly this string; the key pair is then **not** used for signing | accepts only this string |
| empty | no check (key pair still used for signing) | no check |

`-k _` on both programs is what the units, the smoke test and the
integration test use; only that setting was tested. When a client's key does
not match, the ID server logs `Authentication failed ... invalid key` and the
client reports "Key mismatch".

## Relay configuration

Clients choose the relay in this order (client source,
`rendezvous_mediator.rs`): the client's own **Relay Server** setting; else
the relay announced by the ID server (`-r` / `RELAY_SERVERS`); else a relay
compiled into the client (only while its compiled-in ID server is used; the
stock build's is `vd.veesta.net:21117`); else the ID server's host with
port + 1 (21117).

Typical setups:

- **Relay on the same host** (default): leave `RELAY_SERVERS` empty, open
  21117 (and 21119 for WebSocket).
- **Relay elsewhere or on another port**: run `veestadesk-hbbr` there with
  the **same key pair** (copy `id_ed25519` and `id_ed25519.pub`) and the
  same `KEY`, and set `RELAY_SERVERS=relay.example.net[:port]` on the ID
  server.
- **Several relays**: `RELAY_SERVERS=relay1.example.net,relay2.example.net`
  (each with the same key pair); the ID server hands them out in rotation.
- **Always relay**: `ALWAYS_USE_RELAY=Y` in the configuration file, or a
  client connecting with `--relay`.

## Change ID

Since 2026-12-18 `veestadesk-hbbs` implements the client's **Change ID**
request (it used to answer "Not yet supported by the server", as the
upstream open-source server still does). The client sends a `RegisterPk`
message over TCP with `old_id` (current ID), `id` (requested ID) and its
machine UUID; the server (`handle_change_id` in `src/rendezvous_server.rs`)
answers:

| Check (in this order) | Answer on failure | Client shows |
| --- | --- | --- |
| old ID present (a request without one is an ordinary key registration over TCP, which this server does not offer) | `NOT_SUPPORT`, as before the change | ignored by a registering client |
| UUID present | `UUID_MISMATCH` | "Unknown error" |
| new ID matches `^[a-zA-Z][\w-]{5,15}$` (`hbb_common::is_valid_custom_id`) | `INVALID_ID_FORMAT` | "Invalid format" |
| source address not blocked by the server's per-IP limiter | `TOO_FREQUENT` | "Too frequent" |
| old ID registered, the UUID equals the one stored for it, and the request comes from the IP address the device last registered from | `UUID_MISMATCH` | "Unknown error" |
| the device has not made too many key/ID requests in the last 6 seconds (`reg_pk` counter) | `TOO_FREQUENT` | "Too frequent" |
| no other registered device owns the new ID (memory and database) | `ID_EXISTS` | "Not available" |

On success the peer is renamed in memory and in the database
(`PeerMap::change_id` in `src/peer.rs`, `Database::change_id` in
`src/database.rs`, which updates the `id` of the row with the device's
`guid`). The public key, UUID and row are kept, so the device keeps its
identity and simply answers to the new ID; the old ID stops resolving. The
log shows `id changed: <old> -> <new> (<ip>)`; refusals are logged as
`change id <old> -> <new> refused for <ip>`. A request for the current ID
returns OK and changes nothing.

With several ID servers each one must accept the change (the client sends it
to all of them). Clients need a server with this change; against an older
or upstream server they get "Not yet supported by the server". Test status:
see `reports/TEST_REPORT.md`.

Registration over **TCP** is still not offered by this server (a client with
a proxy, "Use WebSocket" or "Disable UDP" registers that way and gets
`NOT_SUPPORT`, exactly as before the change; `handle_tcp` has no
`RegisterPeer` branch), so those client options do not help against it.

Use an address clients can reach, never `127.0.0.1`: besides being useless
to remote clients, the relay treats TCP connections from loopback as its
admin console (next section).

## Loopback admin console

Both programs accept plain-text commands on TCP from `127.0.0.1` / `::1`
only: the ID server on its NAT-test port (21115), the relay on its main port
(21117). A connection from loopback is never handled as a client. `h` lists
the commands:

- ID server: `relay-servers(rs) <separated by ,>`, `reload-geo(rg)`,
  `ip-blocker(ib)`, `ip-changes(ic)`, `punch-requests(pr)`,
  `always-use-relay(aur)`, `test-geo(tg)`.
- Relay: `blacklist-add(ba)`, `blacklist-remove(br)`, `blacklist(b)`,
  `blocklist-add(Ba)`, `blocklist-remove(Br)`, `blocklist(B)`,
  `downgrade-threshold(dt)`, `downgrade-start-check(t)`, `limit-speed(ls)`,
  `total-bandwidth(tb)`, `single-bandwidth(sb)`, `usage(u)`.

For example (upstream behaviour, not exercised in the tests here):

```bash
printf 'h' | nc -q 2 127.0.0.1 21117      # relay commands
printf 'u' | nc -q 2 127.0.0.1 21117      # relay usage per session
printf 'rs' | nc -q 2 127.0.0.1 21115     # relay servers known to the ID server
```

Changes made this way are not persistent. Anyone with a shell on the server
can use this console.

## `veestadesk-utils`

```
Veesta Desk Utilities

Usage:
    veestadesk-utils [command]

Available Commands:
    genkeypair                                   Generate a new keypair
    validatekeypair [public key] [secret key]    Validate an existing keypair
    doctor [veestadesk-server]                   Check for server connection problems
    version                                      Print the version
```

| Command | What it does |
| --- | --- |
| `genkeypair` | prints `Public Key:  <base64>` and `Secret Key:  <base64>` of a new Ed25519 pair (nothing is written to disk) |
| `validatekeypair PUB SEC` | signs a test message with `SEC` and verifies it with `PUB`; prints `Key pair is VALID` (exit 0) or an error such as `Key pair is INVALID` (exit 1) |
| `doctor HOST` | resolves `HOST` (name or IP), compares reverse DNS, and tries TCP connections to ports 21114-21119 (`TCP Port 21116 (hbbs): OK in N ms` or `ERROR`). It still labels 21114 "API" (the commercial upstream server's use of that port); on this server 21114 carries the client update files, so it answers when the port is open and `--updates-dir` is not `none`. UDP and the key are not checked. |
| `version` (also `--version`, `-v`) | `veestadesk-utils 1.1.16` |

Check the installed key pair:

```bash
sudo /opt/veestadesk-server/bin/veestadesk-utils validatekeypair \
     "$(sudo cat /var/lib/veestadesk-server/id_ed25519.pub)" \
     "$(sudo cat /var/lib/veestadesk-server/id_ed25519)"
```

## Version check

`veestadesk-hbbs` makes no outgoing request by default. Only a server built
with `VEESTADESK_UPDATE_URL` set at compile time posts a version check to that
URL once a day and logs `new version is available: …`. The client update tree
on port 21114 is unrelated: the server only *serves* it and never checks it
for its own version. The upstream update API is never contacted.

Updating the server itself is done with `deploy/update.sh` or, in one step
including migration from another installation, with
`scripts/release/server-upgrade.sh`
([SERVER_INSTALLATION.md](SERVER_INSTALLATION.md#updating-or-migrating-an-existing-server-in-one-step)).

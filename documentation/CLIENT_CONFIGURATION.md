# Client configuration

A Veesta Desk client does nothing useful until it knows a Veesta Desk Server:
the **ID server** address and that server's **public key**
(`id_ed25519.pub`, see [SERVER_CONFIGURATION.md](SERVER_CONFIGURATION.md)).
Optionally a relay server and an API server. There are three ways to provide
them: in the user interface, on the command line, or compiled into your own
build. Settings made by the user (UI, command line, imported configuration)
take precedence over compiled-in defaults.

The client is upstream RustDesk 1.5.5 with Veesta Desk identity and
defaults; the configuration mechanisms themselves are upstream's.

## No server configured

A stock build has no server compiled in. Until one is configured:

- the main window shows the status line
  **"No server configured. Set your ID server in the network settings."**;
- the client stays idle: it does not register, gets no usable ID from a
  server, and sends nothing anywhere. The log says
  `No ID server is configured; not registering. Set one in Settings > Network.`;
- it never falls back to the upstream project's public servers.

The integration test checks exactly this (no ID-server traffic, no mention
of an upstream server).

## (a) In the application

**Settings → Network → ID/Relay server** opens a dialog with four fields:

| Field | Value |
| --- | --- |
| ID Server | `id.example.net` or `id.example.net:PORT` (default port 21116) |
| Relay Server | optional; empty = what the ID server announces, else the ID server's host on port 21117 |
| API Server | optional; leave empty with Veesta Desk Server (it has no API server) |
| Key | the server's public key, the contents of `id_ed25519.pub` |

The same dialog has buttons to export the four values to the clipboard as a
configuration string and to import such a string from the clipboard. The
string can be passed to other machines (see `--config` below).

Fill in **ID Server and Key together**. A server installed with the default
`KEY=_` refuses clients whose key differs (the client then shows
"Key mismatch").

## (b) Command line (installed Linux client, as root)

These commands work only for an **installed** client (the executable is under
`/usr`, as with the `.deb`) and only as **root**; otherwise they print
`Installation and administrative privileges required!`. They pass the
setting over IPC to the running Veesta Desk service process, so the service
must be running. They print `Settings are disabled!` if the build disabled
changing settings from the command line.

```bash
sudo veestadesk --option custom-rendezvous-server id.example.net
sudo veestadesk --option relay-server relay.example.net      # optional
sudo veestadesk --option key 'PUBLIC_KEY_FROM_id_ed25519.pub'
sudo veestadesk --option api-server ''                         # optional
sudo veestadesk --option custom-rendezvous-server              # one argument: print the current value
sudo veestadesk --password 'a-strong-password'                 # set the permanent password; prints "Done!"
sudo veestadesk --get-id                                       # print this machine's ID
sudo veestadesk --set-id 123456789                             # change the ID (if allowed)
```

The first five commands, `--password` and `--get-id` are what the
integration test used to set up its host (with the service process running
as root), so they are tested. `--set-id` is not.

All four server values at once, in the same `name=value` form that Windows
executable names use:

```bash
sudo veestadesk --config 'host=id.example.net,key=PUBLIC_KEY,relay=relay.example.net'
```

`host=` is required; `key=`, `relay=`, `api=` are optional and are set to
empty when left out. `--config` also accepts the configuration string
exported from the dialog. (Upstream behaviour from `src/custom_server.rs` and
`src/core_main.rs`; not tested here.)

Connecting from the command line (as any user):

```bash
veestadesk --connect 123456789 --password 'the-password'          # direct if possible
veestadesk --connect 123456789 --password 'the-password' --relay  # force the relay
```

Both were used in the integration test. A peer on a different server can be
addressed as `ID@host?key=KEY`.

### Configuration through the executable name (Windows)

On Windows the client also reads server settings from its own file name,
e.g. `veestadesk-host=id.example.net,key=PUBLIC_KEY,relay=relay.example.net,.exe`
(parsing in `src/custom_server.rs`, `get_license_from_exe_name` in
`src/platform/windows.rs`). This is Windows-only upstream behaviour and was
not tested; see [BUILD_WINDOWS.md](BUILD_WINDOWS.md).

## (c) Build-time defaults (`VEESTADESK_*`)

A deployment can compile its own defaults into the client. The variables are
read by the Rust compiler (`option_env!`) **when the core library is built**,
so set them in the environment of the cargo step (e.g. before
`scripts/build/build-client-linux.sh`). They are not read at run time.

Most are defined in `libs/hbb_common/src/branding.rs`, the single definition
of the product's names and build-time settings; the three update-signing
variables are read in `src/common.rs` and `src/update_metadata.rs`.

### Server endpoints

| Variable | Default | Meaning |
| --- | --- | --- |
| `VEESTADESK_ID_SERVER` | none | ID/rendezvous server, `host` or `host:port`. Becomes the default ID server when the user has not set one. |
| `VEESTADESK_SERVER_PUBLIC_KEY` | none | public key of that ID server (base64, contents of `id_ed25519.pub`). |
| `VEESTADESK_RELAY_SERVER` | none | relay server. Used only while the compiled-in ID server is in use; once a user sets their own ID server, the relay comes from their settings or their server. |
| `VEESTADESK_API_SERVER` | none | API server URL, used when the user configured no server. Veesta Desk Server has no API server; leave it unset unless you run one. |

**ID server and public key go together.** When no key is configured by the
user, the client uses the compiled-in key for *whatever* ID server is in use.
Consequences:

- compile both or neither. An ID server without its key is refused by a
  server running with `-k _`; a key without an ID server is silently applied
  to any server a user enters without a key;
- a user who points a build with a compiled-in key at a different server
  must also enter that server's key, or they get "Key mismatch".

Example:

```bash
export VEESTADESK_ID_SERVER=id.example.net
export VEESTADESK_SERVER_PUBLIC_KEY="$(cat id_ed25519.pub)"
export VEESTADESK_RELAY_SERVER=relay.example.net      # optional
scripts/build/build-client-linux.sh
```

Not tested: the builds made in this workspace used no `VEESTADESK_*`
variable; the server was always configured at run time.

### Updates

| Variable | Default | Meaning |
| --- | --- | --- |
| `VEESTADESK_UPDATE_URL` | none | version-check endpoint. Unset = no version check is ever made. |
| `VEESTADESK_UPDATE_GITHUB_REPO` | none | `owner/name` of the GitHub repository whose signed releases the updater accepts (letters, digits, `-`, `_`, `.`). |
| `VEESTADESK_UPDATE_PUBLIC_KEY` | none | base64 of the 32-byte Ed25519 public key that signs update metadata. |
| `VEESTADESK_UPDATE_KEY_ID` | none | key id written into the signature file; must be non-empty. |

Self-update is **off** unless a release source and a signing key are
supplied. The version check and the update UI need both
`VEESTADESK_UPDATE_URL` and `VEESTADESK_UPDATE_GITHUB_REPO`; installing an
update additionally needs `VEESTADESK_UPDATE_PUBLIC_KEY` and
`VEESTADESK_UPDATE_KEY_ID`, because without a trusted key every signature
check fails. The upstream project's release key is deliberately not trusted,
so a Veesta Desk client never installs upstream binaries. No update path was
exercised in this workspace.

### Web pages and source

| Variable | Default | Meaning |
| --- | --- | --- |
| `VEESTADESK_WEBSITE_URL` | `https://veesta.com` | product website |
| `VEESTADESK_SUPPORT_URL` | `https://veesta.com/docs/en/technical-support` | support page |
| `VEESTADESK_DOCS_URL` | `https://veesta.com/docs/en` | base of documentation links (links are built as `<base>/<path>`) |
| `VEESTADESK_PRIVACY_URL` | `https://veesta.com/privacy.html` | privacy statement |
| `VEESTADESK_DOWNLOAD_URL` | `https://veesta.com/download` | download page |
| `VEESTADESK_SOURCE_URL` | none | where the Corresponding Source of this build is offered (AGPL-3.0); shown on the About page |

The web-page defaults follow the owner's rule that each upstream web address
maps to the same host and path under `veesta.com`. Whether those pages exist
on `veesta.com` is outside this project.

## Names and identifiers

| Thing | Value |
| --- | --- |
| Identifier form (`APP_NAME`) | `VeestaDesk` — configuration and log directories, IPC sockets, registry keys, Windows service, install directory. No spaces. |
| Display name (`APP_DISPLAY_NAME`) | `Veesta Desk` — window titles, menus, dialogs, notifications, desktop entry. |
| Executable / package / URL scheme | `veestadesk` |
| Application id | `com.veesta.veestadesk` (GTK application id, D-Bus name, bundle id, Android package) |
| Core library | `libveestadesk.so` |

Scripts and configuration must use the identifier form; people see the
display name.

## Files on Linux

| What | Where |
| --- | --- |
| Program | `/usr/share/veestadesk/` (`veestadesk`, `lib/libveestadesk.so`, `data/`), symlink `/usr/bin/veestadesk` |
| Service unit | `/usr/lib/systemd/system/veestadesk.service` (copied from `/usr/share/veestadesk/files/systemd/` by the package's `postinst` when systemd is PID 1). It runs `veestadesk --service` as root. |
| Per-user configuration | `~/.config/veestadesk/` — `VeestaDesk.toml` (ID, password, keys of this client), `VeestaDesk2.toml` (options such as `custom-rendezvous-server`, `relay-server`, `key`, `api-server`), and further `VeestaDesk*.toml` files |
| Logs | `~/.local/share/logs/VeestaDesk/`, one subdirectory per process role (e.g. `server/`) |
| IPC sockets | `/tmp/VeestaDesk-<uid>/` (e.g. `/tmp/VeestaDesk-0/ipc` for root); `/tmp/VeestaDesk-service/` for the root service channel |

The configuration of the background service is in the home directory of the
account it runs as (for the systemd unit, root). That follows upstream and
was not verified under systemd here.

The options file can also be written directly; the integration test
configures its controller client like this before starting it:

```toml
# ~/.config/veestadesk/VeestaDesk2.toml
[options]
custom-rendezvous-server = 'id.example.net'
relay-server = 'id.example.net'
key = 'PUBLIC_KEY'
```

Two clients on the same machine derive the same ID from the MAC address. For
tests, give the second one an explicit `id = '...'` in its
`~/.config/veestadesk/VeestaDesk.toml`.

## `veestadesk://` links

The package registers the URL scheme `veestadesk://` (desktop entry
`veestadesk-link.desktop`, `MimeType=x-scheme-handler/veestadesk`). The
forms handled by the application (`flutter/lib/common.dart`) include:

| Link | Action |
| --- | --- |
| `veestadesk://<ID>` | connect to `<ID>` |
| `veestadesk://<ID>/r` | connect through the relay |
| `veestadesk://connection/new/<ID>` | connect (compatibility form) |
| `veestadesk://connect/<ID>`, `file-transfer/<ID>`, `view-camera/<ID>`, `port-forward/<ID>`, `rdp/<ID>`, `terminal/<ID>`, `terminal-admin/<ID>`, `play/<ID>` | open that kind of session |
| `?key=<KEY>` on any of the above | use that server key for the peer |
| `veestadesk://config/<string>`, `veestadesk://password/<pw>` | Android/iOS only, and only if the build enables them |

These are upstream behaviours under the new scheme; they were not exercised
in the tests here.

## Security-relevant notes

- The key is what lets a client detect a server impersonating yours. Always
  configure it; do not run the server with an empty `KEY`.
- The permanent password set with `--password` protects unattended access to
  the machine; choose a strong one.
- The client never talks to the upstream project's ID, relay, API or update
  services, whatever is configured or not.

# Client configuration

A Veesta Desk client needs a Veesta Desk Server: the **ID server** address
and that server's **public key** (`id_ed25519.pub`, see
[SERVER_CONFIGURATION.md](SERVER_CONFIGURATION.md)), optionally a relay
server and an API server. A stock build already contains the company's own
server (below). There are three ways to point a client somewhere else: in
the user interface, on the command line, or compiled into your own build.
Settings made by the user (UI, command line, imported configuration) take
precedence over compiled-in defaults.

The client is upstream RustDesk 1.5.5 with Veesta Desk identity and
defaults; the configuration mechanisms themselves are upstream's.

## The built-in server

Since 2026-12-18, at the owner's request, every build contains the company
server as its default (`hbb_common/src/branding.rs`, `DEFAULT_ID_SERVER`,
`DEFAULT_RELAY_SERVER`, `DEFAULT_SERVER_PUBLIC_KEY`). Since 2026-12-19 the
server is addressed by a **host name** instead of its IP address:

| Setting | Compiled-in default |
| --- | --- |
| ID server | `vd.veesta.net:21116` |
| Relay server | `vd.veesta.net:21117` |
| Public key | `b5I8qg5T2rx64RjCTC1UKl2DN3gxIxDGg2k6K0arFis=` |
| API server | none |
| Update (version-check) URL | none |

> **Action required before clients can connect: create the DNS record.**
> `vd.veesta.net` must be an **A record pointing at the server,
> `2.144.25.25`**. When checked from the build environment on 2026-12-19,
> `vd.veesta.net` — like every other name under `veesta.net` and
> `veesta.com` (a wildcard record) — resolved to `62.210.16.61`, a web host,
> **not** to `2.144.25.25`. Until the owner creates the specific record,
> clients built with this default cannot reach the server. Check with
> `dig +short vd.veesta.net` (expected answer: `2.144.25.25`). Keep the TTL
> moderate (for example 300-3600 s) so a later move takes effect quickly.
>
> The owner's message used `vd.veesta.com` as an example and gave
> `vd.veesta.net` as the actual values; the build uses `vd.veesta.net`.

How the built-in server is used (`Config::get_rendezvous_server()` /
`get_rendezvous_servers()` in `libs/hbb_common/src/config.rs`,
`builtin_relay_server()` and `get_key()` in `src/common.rs`):

- The built-in ID server, relay and key are used **internally** whenever the
  user's ID-server setting (`custom-rendezvous-server`) is empty. They are
  **never copied into the user's settings**: **Settings → Network → ID/Relay
  server** opens with empty fields (Flutter: `ServerConfig` in
  `flutter/lib/common.dart`, dialog in
  `flutter/lib/desktop/pages/desktop_setting_page.dart`; legacy Sciter UI:
  `open_custom_server_dialog()` in `src/ui/index.tis`), and **Export server
  config** exports only what is in those fields, i.e. nothing.
- As soon as a user (or `--option`, `--config`, an imported configuration
  string) enters an ID server there, that server is used instead; the
  compiled-in relay is then no longer used (`builtin_relay_server()`).
  Clearing the fields again returns to the built-in server.
- "Not visible" means not shown in the user interface. The host name is
  still present in the program binary, appears in log files and is visible in
  network traffic (DNS lookups, connections), so it is not a secret.
- Moving the server to another machine later only needs a DNS change; no new
  clients have to be shipped (that was the reason for replacing the IP).
- Each value can be replaced at build time with `VEESTADESK_ID_SERVER`,
  `VEESTADESK_RELAY_SERVER` and `VEESTADESK_SERVER_PUBLIC_KEY`
  ([(c)](#c-build-time-defaults-veestadesk_)). Setting a variable to the
  **empty string** removes that default; with `VEESTADESK_ID_SERVER=""` the
  build has no built-in server at all.
- A build without any ID server (user or compiled-in) stays idle: the main
  window shows **"No server configured. Set your ID server in the network
  settings."**, the log says
  `No ID server is configured; not registering. Set one in Settings > Network.`,
  and nothing is sent anywhere. The client never falls back to the upstream
  project's public servers.
- The key is the server's **public** key. It only lets clients verify that
  they talk to the right server, so embedding it in the client is safe.

Advice to the owner:

- **Create and keep the DNS record** `vd.veesta.net` → `2.144.25.25` (see
  the box above). The host is under `veesta.net`, so the client's
  `is_public()` check (`src/common.rs`, matches `veesta.com` hosts only) does
  not apply to it. Warning for later: a server name under `veesta.com` *would*
  trigger it (UDP/IPv6 hole punching and WebRTC default to on, the API
  heartbeat and audit calls are skipped), so review that before choosing one.
- **Back up the server's private key** (`id_ed25519` in
  `/var/lib/veestadesk-server`, `backup.sh`). Every shipped client trusts
  only the matching public key: if the server is reinstalled with a new key
  pair, every shipped client rejects it ("Key mismatch") until users enter
  the new key or install a new build.

Which of this was tested: see `reports/TEST_REPORT.md`.

### More than one ID server

A build may compile in up to two additional ID servers with
`VEESTADESK_ID_SERVER_2` and `VEESTADESK_ID_SERVER_3`
(`branding::DEFAULT_ID_SERVERS`). They must share the **same key pair** as
the first, because only one public key is compiled in. The client registers
with every listed server and prefers the one with the lowest latency
(upstream mechanism, `Config::get_rendezvous_servers()` /
`Config::update_latency()` in `libs/hbb_common/src/config.rs`). Each ID
server keeps its **own peer database**; they do not synchronise. A server
entered by the user in Settings is always a single server and replaces the
whole list. Changing the ID (below) is sent to every listed server, and the
new ID is adopted only when all of them accept it.

On the server side, one `veestadesk-hbbs` can announce several relay
servers (`-r a,b` / `RELAY_SERVERS=a,b`); it hands them out in rotation
([SERVER_CONFIGURATION.md](SERVER_CONFIGURATION.md#relay-configuration)).

### Account pages

**Settings → Account**, login, the address book and device groups are hidden
unless an API server is known: compiled in (`VEESTADESK_API_SERVER`) or
entered in **Settings → Network → API Server** (`is_api_server_configured()`
in `src/common.rs`, used by `is_disable_account` in `src/flutter_ffi.rs`).
Signing in needs an account (API) service; the open-source server has none.
That service is part of the upstream commercial server, which this project
does not reproduce. (This applies to the Flutter UI; the legacy Sciter UI of
the 32-bit Windows build is not affected by this change.)

## (a) In the application

**Settings → Network → ID/Relay server** opens a dialog with four fields:

| Field | Value |
| --- | --- |
| ID Server | `id.example.net` or `id.example.net:PORT` (default port 21116) |
| Relay Server | optional; empty = what the ID server announces, else the ID server's host on port 21117 |
| API Server | optional; leave empty with Veesta Desk Server (it has no API server). Entering one also makes the account pages appear. |
| Key | the server's public key, the contents of `id_ed25519.pub` |

All fields empty = the built-in server, which is used internally and is not
filled into the fields (see [the built-in server](#the-built-in-server)).
The same dialog has buttons to export the four values to the clipboard as a
configuration string (empty fields export nothing) and to import such a
string from the clipboard. The string can be passed to other
machines (see `--config` below).

Fill in **ID Server and Key together**. With the Key field empty the client
uses the compiled-in key (the company server's), so a different server
running with the default `KEY=_` refuses it and the client shows
"Key mismatch".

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
sudo veestadesk --set-id office-pc-01                          # change the ID (needs a server with "Change ID", below)
```

These are what the integration test uses to set up its host (with the
service process running as root); for what was tested see
`reports/TEST_REPORT.md`.

### Changing the ID

The ID can be changed in the client (desktop: **Settings → Security → ID →
Change ID**; mobile: the menu of the share-screen page) or with
`sudo veestadesk --set-id <new-id>` (installed client, root). The server
must support it: Veesta Desk Server does since 2026-12-18
(`veestadesk-server/src/rendezvous_server.rs` `handle_change_id`,
`src/peer.rs` `change_id`, `src/database.rs` `change_id`). An older or
upstream open-source server answers **"Not yet supported by the server"**.

The server accepts the change only when:

- the new ID matches `^[a-zA-Z][\w-]{5,15}$` (starts with a letter, 6-16
  characters: letters, digits, `_`, `-`); otherwise "Invalid format";
- the request presents the machine UUID registered for the old ID **and**
  comes from the IP address the device last registered from; otherwise the
  client shows "Unknown error";
- no other device owns the new ID; otherwise "Not available";
- it is not rate-limited (per source address and per device); otherwise
  "Too frequent".

The device keeps its key pair and its database row; only the ID changes, and
the old ID stops reaching it. See [SERVER_CONFIGURATION.md](SERVER_CONFIGURATION.md#change-id).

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
addressed as `ID@host?key=KEY`. `ID@vd` addresses a peer through the
**built-in** server even when this client is configured for another one
(`branding::BUILTIN_SERVER_ALIAS`; `is_builtin_server_alias()` in
`src/client.rs`); no key is needed. Upstream's spelling `ID@public` is still
accepted and means the same.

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
| `VEESTADESK_ID_SERVER` | `vd.veesta.net:21116` | ID/rendezvous server, `host` or `host:port`. Used when the user has not set one. Empty string = no built-in server. |
| `VEESTADESK_ID_SERVER_2`, `VEESTADESK_ID_SERVER_3` | none | additional ID servers sharing the same key pair ([more than one ID server](#more-than-one-id-server)). Ignored when `VEESTADESK_ID_SERVER` is empty. |
| `VEESTADESK_SERVER_PUBLIC_KEY` | `b5I8qg5T2rx64RjCTC1UKl2DN3gxIxDGg2k6K0arFis=` | public key of that ID server (base64, contents of `id_ed25519.pub`). |
| `VEESTADESK_RELAY_SERVER` | `vd.veesta.net:21117` | relay server. Used only while the compiled-in ID server is in use; once a user sets their own ID server, the relay comes from their settings or their server. |
| `VEESTADESK_API_SERVER` | none | API server URL, used when the user configured no server. Veesta Desk Server has no API server; leave it unset unless you run one. Setting it makes the account pages appear. |

**ID server and public key go together.** When no key is configured by the
user, the client uses the compiled-in key for *whatever* ID server is in use.
Consequences:

- replace both or neither. An ID server without its key is refused by a
  server running with `-k _`; a key without an ID server is silently applied
  to any server a user enters without a key;
- because a key is now compiled in by default, a user who points a stock
  build at a different server must also enter that server's key, or they
  get "Key mismatch".

Example (a build for another server):

```bash
export VEESTADESK_ID_SERVER=id.example.net
export VEESTADESK_SERVER_PUBLIC_KEY="$(cat id_ed25519.pub)"
export VEESTADESK_RELAY_SERVER=relay.example.net      # optional
scripts/build/build-client-linux.sh
```

A build with no built-in server:

```bash
export VEESTADESK_ID_SERVER= VEESTADESK_RELAY_SERVER= VEESTADESK_SERVER_PUBLIC_KEY=
scripts/build/build-client-linux.sh
```

An exported but empty variable counts as "set to empty" (`option_env!`
returns `Some("")`), so a build script or CI job that passes an empty input
through as a variable removes the default. Unset the variable instead to
keep it.

### Updates

| Variable | Default | Meaning |
| --- | --- | --- |
| `VEESTADESK_UPDATE_URL` | none | version-check endpoint. Unset = no version check is ever made. |
| `VEESTADESK_UPDATE_GITHUB_REPO` | none | `owner/name` of the GitHub repository whose signed releases the updater accepts (letters, digits, `-`, `_`, `.`). |
| `VEESTADESK_UPDATE_PUBLIC_KEY` | none | base64 of the 32-byte Ed25519 public key that signs update metadata. |
| `VEESTADESK_UPDATE_KEY_ID` | none | key id written into the signature file; must be non-empty. |

How they are used: [How clients learn about updates](#how-clients-learn-about-updates).

### Web pages and source

| Variable | Default | Meaning |
| --- | --- | --- |
| `VEESTADESK_WEBSITE_URL` | `https://www.veesta.com` | product website |
| `VEESTADESK_SUPPORT_URL` | `https://www.veesta.com/docs/en/technical-support` | support page |
| `VEESTADESK_DOCS_URL` | `https://www.veesta.com/docs/en` | base of documentation links (links are built as `<base>/<path>`) |
| `VEESTADESK_PRIVACY_URL` | `https://www.veesta.com/privacy.html` | privacy statement |
| `VEESTADESK_DOWNLOAD_URL` | `https://www.veesta.com/download` | download page |
| `VEESTADESK_SOURCE_URL` | none | where the Corresponding Source of this build is offered (AGPL-3.0). The About page shows a "Source code" link only when it is set. |

The web pages default to the company site `www.veesta.com` (owner's
instruction of 2026-12-18), each at the path the upstream site used. The
company domain itself (`COMPANY_DOMAIN`) stays `veesta.com`. Whether those
pages exist is outside this project. Some literal links that the brand
mapping produced elsewhere in the client still read `https://veesta.com/...`
(for example help links in `src/lang/*.rs` and the About box of the legacy
Sciter UI, `src/ui/index.tis`); they do not go through these variables.

## How clients learn about updates

Nothing is hosted yet, so a stock build never checks for updates. The
mechanism, as implemented:

1. **Version check** (`do_check_software_update()` in `src/common.rs`,
   request built by `version_check_request()` in `libs/hbb_common/src/lib.rs`).
   It runs only when the build has both `VEESTADESK_UPDATE_URL` and a valid
   `VEESTADESK_UPDATE_GITHUB_REPO` (`is_update_check_available()`), and the
   user has not turned update checks off. The client sends an HTTP **POST**
   with a JSON body to `VEESTADESK_UPDATE_URL`:

   ```json
   {"os": "<distribution id>", "os_version": "<version>", "arch": "x86_64",
    "device_id": [<bytes of the device fingerprint>], "typ": "veestadesk-client"}
   ```

   The endpoint must answer with HTTP 2xx and JSON `{"url": "<release URL>"}`,
   where the URL is exactly
   `https://github.com/<owner>/<repo>/releases/tag/<release-id>` for the
   repository in `VEESTADESK_UPDATE_GITHUB_REPO` (HTTPS, host `github.com`, no
   port, credentials, query or fragment) and `<release-id>` is `X.Y.Z` or
   `vX.Y.Z` with three numeric parts (`release_id_from_update_url()`,
   `display_version_from_release_id()`). If that version is newer than the
   client's, the client offers the update; anything else (other host, other
   repository, malformed answer) is treated as "no update". The request
   contains a device fingerprint, so the endpoint's operator receives it.
   The server (`veestadesk-hbbs`) uses the same request with
   `"typ": "veestadesk-server"` when built with `VEESTADESK_UPDATE_URL`.
2. **Self-update** (`src/updater.rs`, `src/updater/artifact.rs`,
   `src/update_metadata.rs`). For the announced release the client downloads
   two files from
   `https://github.com/<owner>/<repo>/releases/download/<release-id>/`:
   - `veestadesk-update.json` — metadata: `schema_version` 1, `app`
     `"veestadesk"`, `package_id` `"veestadesk"`, `version` (= the release
     version), `release_id` (= the tag), `published_at`, `signature_key_id`,
     and `artifacts`, a list of `{platform, arch, format, url, file_name,
     size, sha256}`;
   - `veestadesk-update.json.sig` — JSON `{schema_version: 1, algorithm:
     "ed25519", key_id, signature}`, where `signature` is the base64 Ed25519
     signature of the bytes `"Veesta Desk update metadata v1\n"` followed by
     the exact bytes of `veestadesk-update.json`, made with the private key
     whose public half is `VEESTADESK_UPDATE_PUBLIC_KEY` and whose id is
     `VEESTADESK_UPDATE_KEY_ID`.

   Exactly one artifact must match the running client (platform `windows` /
   `macos`, arch `x86_64` / `aarch64`, or `x86` for the 32-bit Sciter build;
   format `exe`, `msi` (Windows MSI installs) or `dmg`), its `url` must be
   that release-download prefix plus `file_name`, and the download must have
   the stated size and SHA-256. The release must therefore contain the two
   metadata files and every installer listed in them. Linux has no
   self-update (format `unknown`); the version check can still tell the user
   about a new release.

Without `VEESTADESK_UPDATE_PUBLIC_KEY` and `VEESTADESK_UPDATE_KEY_ID` every
signature check fails, so self-update is off even if the version check is
configured. The upstream project's release key is deliberately not trusted,
so a Veesta Desk client never installs upstream binaries. Test status: see
`reports/TEST_REPORT.md`.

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
- Clients behind a restrictive firewall: see
  [SERVER_INSTALLATION.md](SERVER_INSTALLATION.md#clients-behind-a-restrictive-firewall).
- The permanent password set with `--password` protects unattended access to
  the machine; choose a strong one.
- The client never talks to the upstream project's ID, relay, API or update
  services, whatever is configured or not.

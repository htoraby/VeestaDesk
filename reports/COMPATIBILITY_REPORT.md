# Compatibility Report

## Selected versions

| Component | Version | Reason |
| --- | --- | --- |
| Client | upstream 1.5.5 (2026-12-08); Veesta Desk product version **1.5.6** since round 7 | newest release tag at acquisition; 1.5.6 because clients update only to a higher version and 1.5.6 is the first release with the update settings |
| Server | upstream 1.1.16 (2026-07-21) | newest release tag; the open-source server that current clients are used with |
| hbb_common | `4aa4ed2` (client pin), `83419b6` (server pin) | exactly what each upstream release pins |

Client and server pin different revisions of the shared library; that is how
upstream ships them. Compatibility rests on the protobuf protocol, which is
backward compatible between those revisions.

## Demonstrated

| Scenario | Result |
| --- | --- |
| Veesta Desk client ↔ Veesta Desk Server: registration with key | works |
| Veesta Desk ↔ Veesta Desk, direct session brokered by the ID server | works |
| Veesta Desk ↔ Veesta Desk, relayed session | works |
| Veesta Desk client changes its ID through Veesta Desk Server (Change ID) | works (2026-12-18; repeated in rounds 6 and 7, 2026-12-19) |
| Veesta Desk client 1.5.6 ← update notice from Veesta Desk Server (signed `latest.json` on TCP 21114) | works on Linux (round 7, update end-to-end test, offered 1.5.7); download and installation not tested (Windows/macOS only) |
| Upstream client 1.5.5 → Veesta Desk host via Veesta Desk Server | works (tested 2026-12-17 with the previous builds; not repeated) |
| Veesta Desk → upstream host; any client ↔ upstream server | not tested |
| Upstream client using Change ID against Veesta Desk Server | not tested |
| Any client ↔ the company server (`2.144.25.25`, built in as `vd.veesta.net` since round 6) | not tested. `vd.veesta.net` resolves to `2.144.25.25` (checked 2026-12-19). The server has **not** been updated (no Change ID, no update files on 21114) until the owner runs `scripts/release/server-upgrade.sh` there (`KNOWN_ISSUES.md` items 1-3) |

Details and evidence: `TEST_REPORT.md`. The current results (round 7,
2026-12-19) come from the round-7 `veestadesk-1.5.6.deb` and the glibc
server build; the deployment test used the packaged static binaries.

## The protocol is unchanged

No protocol definition was modified: `git diff 1.5.5 veestadesk --
libs/base/protos` and the `protos/` directory of both fork branches show no
change. Ports (21115-21119), key exchange, password handling and the
rendezvous/relay messages are untouched. Since round 7 `veestadesk-hbbs`
also listens on **TCP 21114** (ID port − 2) and serves the client update
files read-only under `/updates/` (plain HTTP; `--updates-dir none` turns
it off). Upstream uses that port for the commercial server's web API;
requests to `/api/…` there now get "404 Not Found" instead of a refused
connection (the open-source upstream server does not listen on 21114). Identifiers that travel between
peers or are fixed by third-party binaries keep their upstream spelling on
purpose:

| Kept | Why |
| --- | --- |
| `rustdesk_idd`, `rustdesk_virtual_displays` | values exchanged between peers |
| `/@rustdesk/…` Android storage paths | sent over the file-transfer channel |
| help-link keys `rustdesk docs …` | a peer sends the key, the receiver looks it up |
| `RustDeskIddDriver`, `RustDeskPrinterDriver`, privacy window class | fixed by upstream's signed Windows drivers / helper DLL |
| "RustDesk Server Pro" | names the upstream commercial server the client can also talk to |

**Change ID** (2026-12-18) is a server-side addition that uses the
existing `RegisterPk` message (`old_id`, `id`, `uuid`) and the existing
result codes; no message was added. Against the upstream open-source server
(or an older Veesta Desk Server) the client gets "Not yet supported by the
server", as before. The server still does not offer key registration over
TCP, so clients that register over TCP (proxy, "Use WebSocket", "Disable
UDP") cannot register with it; that is upstream open-source server
behaviour.

The address alias `<id>@vd` reaches a peer through the client's built-in
server; upstream's `<id>@public` is still accepted with the same meaning.
Both are interpreted by the client (`is_builtin_server_alias()` in
`src/client.rs`); the alias is not exercised by any test yet.

Changed on purpose: the self-update metadata format uses Veesta Desk's own
application id and signature context, so upstream-signed update metadata can
never validate. Since round 7 the client checks for updates with a plain
**GET** of `<base>/latest.json` (base `http://vd.veesta.net:21114/updates`)
instead of upstream's POST with OS, architecture and fingerprint; the
release tree has the same layout as GitHub Releases, so a build can still
point at a GitHub repository (`VEESTADESK_UPDATE_GITHUB_REPO`).

**Upgrading from 1.5.5:** clients only update to a higher version and
1.5.5 has no update settings, so every installation of 1.5.5 has to be
upgraded to 1.5.6 by hand once; from 1.5.6 on, updates are offered by the
company server.

## Coexistence with RustDesk on one machine

| Item | RustDesk | Veesta Desk |
| --- | --- | --- |
| Package / executable | `rustdesk` | `veestadesk` |
| Install directory | `/usr/share/rustdesk` | `/usr/share/veestadesk` |
| User configuration | `~/.config/rustdesk` | `~/.config/veestadesk` |
| Logs | `~/.local/share/logs/RustDesk` | `~/.local/share/logs/VeestaDesk` |
| IPC | `/tmp/RustDesk-<uid>` | `/tmp/VeestaDesk-<uid>` |
| Desktop entry, icon, service | `rustdesk.*` | `veestadesk.*` |
| URL scheme / D-Bus name | `rustdesk://`, `org.rustdesk.rustdesk` | `veestadesk://`, `com.veesta.veestadesk` |
| Windows (not tested) | `…\RustDesk`, service `RustDesk` | `…\VeestaDesk`, service `VeestaDesk`, own MSI upgrade code and component GUIDs |

Verified on Linux: both packages installed together share no file and both
clients ran at the same time. Shared by design: the default network ports
(direct IP access 21118 and LAN discovery, when enabled) and, on Windows, the
upstream virtual-display and printer drivers.

## Platform compatibility

- Linux packages: built on Ubuntu 24.04, require glibc ≥ 2.38. Older
  distributions need a build in an older environment, as upstream does.
- Server archive: statically linked, no glibc requirement.
- Windows: x64 client (Flutter UI) and a 32-bit (x86) client with the
  legacy Sciter UI (workflow job `build-windows-x86`; built in run 5 and,
  from round-6 sources, in run 7; the round-7 (1.5.6) build in run 8,
  both jobs succeeded; not tested on Windows); the x86 client has fewer features than
  the Flutter UI.
- Self-install of updates exists on Windows and macOS only; Linux clients
  show a notice with a download link.
- Two clients on one machine derive the same ID from the MAC address
  (upstream behaviour); relevant only for testing.

## Unreleased upstream server changes

Upstream `rustdesk-server` has 27 commits after 1.1.16 that are in no
release, several of them hardening (key file permissions, message size
bounds, relay UUID validation, TLS library update). They are not included.
The key-file issue is mitigated in the service units (`UMask=0077`). Take the
next upstream server release with `documentation/UPSTREAM_UPDATE_GUIDE.md`.

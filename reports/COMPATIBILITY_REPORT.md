# Compatibility Report

## Selected versions

| Component | Version | Reason |
| --- | --- | --- |
| Client | upstream 1.5.5 (2026-12-08) | newest release tag at acquisition |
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
| Veesta Desk client changes its ID through Veesta Desk Server (Change ID) | works (2026-12-18; repeated in round 6, 2026-12-19) |
| Upstream client 1.5.5 → Veesta Desk host via Veesta Desk Server | works (tested 2026-12-17 with the previous builds; not repeated) |
| Veesta Desk → upstream host; any client ↔ upstream server | not tested |
| Upstream client using Change ID against Veesta Desk Server | not tested |
| Any client ↔ the company server (`2.144.25.25`, built in as `vd.veesta.net` since round 6) | not tested; on 2026-12-19 `vd.veesta.net` did not yet resolve to that server (`KNOWN_ISSUES.md` item 1) |

Details and evidence: `TEST_REPORT.md`. The current results (round 6,
2026-12-19) come from the round-6 `.deb` and the glibc server build.

## The protocol is unchanged

No protocol definition was modified: `git diff 1.5.5 veestadesk --
libs/base/protos` and the `protos/` directory of both fork branches show no
change. Ports (21115-21119), key exchange, password handling and the
rendezvous/relay messages are untouched. Identifiers that travel between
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
never validate.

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
  legacy Sciter UI (workflow job `build-windows-x86`; built in run 5 and, from
  round-6 sources, in run 7 (run 6 was cancelled because of runner network
  failures); not tested on Windows); the x86 client has fewer features
  than the Flutter UI.
- Two clients on one machine derive the same ID from the MAC address
  (upstream behaviour); relevant only for testing.

## Unreleased upstream server changes

Upstream `rustdesk-server` has 27 commits after 1.1.16 that are in no
release, several of them hardening (key file permissions, message size
bounds, relay UUID validation, TLS library update). They are not included.
The key-file issue is mitigated in the service units (`UMask=0077`). Take the
next upstream server release with `documentation/UPSTREAM_UPDATE_GUIDE.md`.

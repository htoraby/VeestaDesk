# Test Report

Session of 2026-12-17. Every result below was observed; raw data is in
`logs/` and `evidence/`. Summary of facts: `logs/test-facts.txt`.

## Summary

| Suite | Script | Result |
| --- | --- | --- |
| Client unit tests (Rust) | `scripts/test/run-client-tests.sh` | hbb_common branding 5/5, library 283 passed / 1 ignored, scrap 20/20, clipboard 21/21 |
| Client unit tests (Flutter) | same | 203 passed, 1 skipped |
| Server tests | `scripts/test/run-server-tests.sh` | 28/28 (glibc and static builds) |
| Server deployment | `sudo scripts/test/test-server-deploy.sh` | 40/40 |
| Client ↔ server integration | `sudo scripts/test/integration-test.sh` | 23/23 (final `.deb` + static server) |
| Interoperability / coexistence | manual, `evidence/interop/` | passed (one direction) |
| Screenshots | `scripts/test/screenshot-client.sh` | 10/10 |
| Branding audit | `scripts/test/branding-audit.py --artifacts artifacts` | 0 unexplained (see `BRANDING_AUDIT.md`) |

The client commands are the ones upstream CI runs. On the first run of the
library tests 279 passed and 3 failed; all three were fixtures that still
assumed the old product name (the SHA-256 digest and the length of a renamed
sample payload, and the translation-spelling test). They were corrected and
the suite re-run. Tests compiled only for Windows or macOS were **not run**;
their fixtures were updated by inspection.

## Integration test

One machine, non-loopback address, no external service:
an isolated Veesta Desk Server with a freshly generated key; a host client
(root, Xvfb `:91`) configured through the CLI; a controller client (second
Unix user, Xvfb `:92`).

| Step | Checks |
| --- | --- |
| Server | ID and relay servers listening |
| Host | password set via CLI, ID obtained, public key registered with the ID server, server key confirmed, config in `~/.config/veestadesk` |
| Direct session | session window opens, `secure_connection ok`, hole punch brokered by the ID server, controller shows the host's screen (colour comparison with the host screenshot), controller pointer moves the host pointer |
| Relayed session (`--relay`) | relay server pairs the peers, picture shown |
| Wrong password | no picture, host does not start capture, UI shows "Wrong password" |
| Wrong server key | no picture, client logs `Key mismatch`, server logs `Authentication failed … invalid key` |
| No server configured | client idle, shows "No server configured…", sends nothing to the server |

Evidence: `evidence/integration/results.txt`, `session-direct.png`,
`session-relay.png`, `session-wrong-password.png`, `session-wrong-key.png`,
`no-server-configured.png`, client and server logs (keys and passwords
redacted).

## Security-relevant checks

| Property | How it was checked | Result |
| --- | --- | --- |
| Server key enforcement | client with a different key | rejected |
| Password authentication | wrong password | rejected, no capture started |
| Encrypted channel | `secure_connection ok`, UI shield | present for direct and relayed sessions |
| No fallback to upstream services | unconfigured client; strings of the shipped library | nothing sent; no upstream host or key in the binary |
| Unprivileged service | deployment test | servers run as `veestadesk`, not root |
| Private key protection | deployment and smoke test | `id_ed25519` mode 0600, data directory 0750 |
| Self-update trust | unit tests of the update-metadata verifier | pass; no trusted key is compiled in, so every signature check fails closed |

## Interoperability and coexistence

The unmodified upstream client 1.5.5 was installed next to Veesta Desk: the
two packages share no file. The upstream client then opened an encrypted
session to a Veesta Desk host through the Veesta Desk Server and displayed
its screen (`evidence/interop/`). The opposite direction and an upstream
server were not tested.

## Screenshots

`screenshots/client-{main,settings,network,about}-{en,fa}.png`: window title
"Veesta Desk", placeholder icon, "No server configured…" status, About page
with the derivative-work notice, Persian translations of the new messages.
The application does not mirror its layout for Persian (upstream behaviour),
so mixed Latin/Persian lines are laid out left to right.

## Not tested

- Anything under a running systemd (units verified with `systemd-analyze`
  and exercised with the units' exact user, umask and arguments).
- RPM installation; Flatpak, AppImage, pacman packages.
- Windows, macOS, Android, iOS clients; the server's Windows GUI.
- NAT traversal between different networks, UDP hole punching between hosts,
  IPv6, file transfer, audio, clipboard, multi-monitor, Wayland capture,
  hardware codecs, long-running stability and load.

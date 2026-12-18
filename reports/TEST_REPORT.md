# Test Report

Sessions of 2026-12-17 and 2026-12-18 (round 5). Every result below was
observed; raw data is in `logs/` and `evidence/`. Summary of facts of the
first session: `logs/test-facts.txt`; round-5 logs: `logs/*-r5.log`. The
"Run" column says which builds a result belongs to: suites marked
2026-12-17 were **not** re-run after today's changes.

## Summary

| Suite | Script | Run | Result |
| --- | --- | --- | --- |
| Client unit tests (Rust) | `scripts/test/run-client-tests.sh` | 2026-12-18, `logs/client-tests-r5.log` | hbb_common branding 5 passed, library 283 passed, scrap 20 passed, clipboard 21 passed, 0 failed (on 2026-12-17 the library run also reported 1 ignored; the round-5 log records only the passed count) |
| Client unit tests (Flutter) | same | 2026-12-18 | 203 passed, 1 skipped (`+203 ~1: All tests passed`) |
| Server tests | `scripts/test/run-server-tests.sh` | 2026-12-18, `logs/server-tests-r5.log` | 28 passed, 0 failed, on the **glibc** build (`target/release`). On 2026-12-17 the static build also passed 28/28; the round-5 static binaries were not run through this suite |
| Server deployment | `sudo scripts/test/test-server-deploy.sh` | 2026-12-17 only | 40/40 on the previous server package; **not re-run** with today's package |
| Client ↔ server integration | `sudo scripts/test/integration-test.sh` | 2026-12-18, `logs/integration-r5.log` | **28 passed, 0 failed** (round-5 `.deb` + round-5 **glibc** server build) |
| Interoperability / coexistence | manual, `evidence/interop/` | 2026-12-17 only | passed (one direction), with the previous builds; not repeated |
| Screenshots | `scripts/test/screenshot-client.sh` | 2026-12-17: 10/10; re-captured 2026-12-18 16:57 UTC | no log of the 2026-12-18 run in `logs/`, so no count is given; see [Screenshots](#screenshots) |
| Legacy Sciter UI compile check | `cargo check --release --features inline` | 2026-12-18, `logs/sciter-check-r5.log` | exit 0 (Linux compile check only; nothing run) |
| Branding audit, sources | `scripts/test/branding-audit.py` | 2026-12-18, `logs/branding-audit-r5.log` | PASS, 0 unexplained (see `BRANDING_AUDIT.md`) |
| Branding audit, with artifacts | `scripts/test/branding-audit.py --artifacts artifacts` | **PASS, 0 unexplained** | re-run 2026-12-18 with the round-5 Linux packages, server binaries and Windows run-5 files (x64 and x86) |

The client commands are the ones upstream CI runs. On 2026-12-17, on the first run of the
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

Round 5 (2026-12-18): **28 passed, 0 failed**, with the round-5
`veestadesk-1.5.5.deb` and the round-5 **glibc** server build. The static
(musl) server binaries that are packaged in `../artifacts/server/linux/`
were built from the same source, but the integration test was **not**
re-run against them. The test never contacts the company server
(2.144.25.25); it overrides the built-in server with its own isolated one.

| Step | Checks |
| --- | --- |
| Server | ID and relay servers listening |
| Host | password set via CLI, ID obtained, public key registered with the ID server, server key confirmed, config in `~/.config/veestadesk` |
| Direct session | session window opens, `secure_connection ok`, hole punch brokered by the ID server, controller shows the host's screen (colour comparison with the host screenshot), controller pointer moves the host pointer |
| Relayed session (`--relay`) | relay server pairs the peers, picture shown |
| Wrong password | no picture, host does not start capture, UI shows "Wrong password" |
| Wrong server key | no picture, client logs `Key mismatch`, server logs `Authentication failed … invalid key` |
| Change ID (new) | `veestadesk --set-id` through the server (`170414324 -> vdtest-28host`), ID server renamed the peer, host reports the new ID, a session by the new ID shows the host's screen, the old ID no longer reaches the host, another (non-root) user cannot change the ID from the command line ("Installation and administrative privileges required!") |
| Built-in default server (new) | the default ID server and its public key are compiled into the client; no upstream server (`rs-ny`/`rs-sg` hosts) is compiled in. A string search in the installed `libveestadesk.so`; no connection to the company server |

The former step "No server configured" was removed: a stock build now has
the company server compiled in, and the test must not contact the owner's
real server.

Evidence: `evidence/integration/results.txt`, `session-direct.png`,
`session-relay.png`, `session-wrong-password.png`, `session-wrong-key.png`,
`session-new-id.png`, `session-old-id.png`, client and server logs (keys and
passwords redacted).

## Security-relevant checks

| Property | How it was checked | Result |
| --- | --- | --- |
| Server key enforcement | client with a different key | rejected |
| Password authentication | wrong password | rejected, no capture started |
| Encrypted channel | `secure_connection ok`, UI shield | present for direct and relayed sessions |
| No fallback to upstream services | integration step 8 (2026-12-18, string search in the installed library); strings of the shipped library (2026-12-17) | no upstream server compiled in; no upstream host or key in the binary (the binary check with artifacts is pending, see summary) |
| Change ID ownership | integration step 7 | a non-root user cannot change the ID from the command line; the server-side UUID/IP check was exercised only on the success path (the host itself) |
| Unprivileged service | deployment test | servers run as `veestadesk`, not root |
| Private key protection | deployment and smoke test | `id_ed25519` mode 0600, data directory 0750 |
| Self-update trust | unit tests of the update-metadata verifier | pass; no trusted key is compiled in, so every signature check fails closed |

## Interoperability and coexistence

The unmodified upstream client 1.5.5 was installed next to Veesta Desk: the
two packages share no file. The upstream client then opened an encrypted
session to a Veesta Desk host through the Veesta Desk Server and displayed
its screen (`evidence/interop/`). The opposite direction and an upstream
server were not tested. This was done with the builds of 2026-12-17 and has
not been repeated with the round-5 builds.

## Screenshots

`screenshots/client-{main,settings,network,about}-{en,fa}.png`. The set
taken on 2026-12-17 (old placeholder icon, "No server configured…" status,
About page with the derivative-work notice) predates today's changes. The
files were **re-captured on 2026-12-18 at 16:57 UTC** with the round-5
build (the About page shows build date 2026-12-18 16:31); at the time of
writing they are in the working tree but not yet committed, and no log of
that run is in `logs/`. They show the new placeholder icon, the About page
with version, build date, fingerprint, ID, "Privacy Statement" and
"Website" only (no licence link, no attribution box), and the status
"Connecting to the Veesta Desk network…". The screenshot script configures
the client with `custom-rendezvous-server = '127.0.0.1'`, so these are not
screenshots of a client using the built-in server, and the Network page
therefore shows the "Allow insecure TLS fallback" and "Disable UDP"
switches. `screenshots/icon-preview.png` is a rendering of the new artwork,
not a screenshot of the running client.
The application does not mirror its layout for Persian (upstream behaviour),
so mixed Latin/Persian lines are laid out left to right.

## Not tested

- The company server 2.144.25.25 itself: no test has connected to it.
  Change ID works there only once the owner's server runs the
  `veestadesk-hbbs` from today's server package.
- Change ID refusals (wrong UUID or IP, invalid format, ID taken, rate
  limit) and Change ID with several ID servers.
- The round-5 static server binaries (server and integration tests ran on
  the glibc build); the server deployment test with today's package.
- The `<id>@vd` alias and the hidden account pages (no test covers them;
  the new About page is only seen in the re-captured screenshots).

- Anything under a running systemd (units verified with `systemd-analyze`
  and exercised with the units' exact user, umask and arguments).
- RPM installation; Flatpak, AppImage, pacman packages.
- Windows, macOS, Android, iOS clients; the server's Windows GUI.
- NAT traversal between different networks, UDP hole punching between hosts,
  IPv6, file transfer, audio, clipboard, multi-monitor, Wayland capture,
  hardware codecs, long-running stability and load.

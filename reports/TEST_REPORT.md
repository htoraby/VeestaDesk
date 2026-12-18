# Test Report

Sessions of 2026-12-17, 2026-12-18 (round 5) and 2026-12-19 (round 6).
Every result below was observed; raw data is in `logs/` and `evidence/`.
Summary of facts of the first session: `logs/test-facts.txt`; round-5 logs:
`logs/*-r5.log`; round-6 logs: `logs/*-r6.log`. The "Run" column says
which builds a result belongs to: suites marked with an earlier date were
**not** re-run after the round-6 changes.

## Summary

| Suite | Script | Run | Result |
| --- | --- | --- | --- |
| Client unit tests (Rust) | `scripts/test/run-client-tests.sh` | round 6, `logs/client-tests-r6.log` | hbb_common branding 5 passed, library 283 passed, scrap 20 passed, clipboard 21 passed, 0 failed (on 2026-12-17 the library run also reported 1 ignored; the round-5 and round-6 logs record only the passed count) |
| Client unit tests (Flutter) | same | round 6 | 203 passed, 1 skipped (`+203 ~1: All tests passed!`) |
| Server tests, glibc build | `scripts/test/run-server-tests.sh` | round 6, `logs/server-tests-r6.log` | **28 passed, 0 failed** on the glibc build (`target/release`) |
| Server tests, packaged static binaries | `scripts/test/run-server-tests.sh --no-cargo` on `artifacts/server/linux/bin` | round 6, `logs/server-tests-musl-r6.log` | **27 passed, 0 failed** (the 28th check, `cargo test`, is skipped by `--no-cargo`). Closes the round-5 gap "packaged musl binaries not run through the server tests" |
| Server deployment | `sudo scripts/test/test-server-deploy.sh` | 2026-12-17 only | 40/40 on the server package of that day; **not re-run** in round 5 or 6 |
| Client ↔ server integration | `sudo scripts/test/integration-test.sh` | round 6, `logs/integration-r6.log` | **28 passed, 0 failed** (round-6 `.deb` + round-6 **glibc** server build) |
| Interoperability / coexistence | manual, `evidence/interop/` | 2026-12-17 only | passed (one direction), with the builds of that day; not repeated |
| Screenshots | `scripts/test/screenshot-client.sh` | round 6, `logs/screenshots-r6.log` | **12 captured, 0 failed**; see [Screenshots](#screenshots) |
| Legacy Sciter UI compile check | `cargo check --release --features inline` | round 5 only, `logs/sciter-check-r5.log` | exit 0 (Linux compile check only; nothing run); not repeated in round 6 |
| Branding audit, sources | `scripts/test/branding-audit.py` | round 6, `logs/branding-audit-r6.log` | PASS, 0 unexplained (see `BRANDING_AUDIT.md`), run together with the artifacts (next row) |
| Branding audit, with artifacts | `scripts/test/branding-audit.py --artifacts artifacts` | round 6, `logs/branding-audit-r6.log` | **PASS, 0 unexplained** with all round-6 artifacts (Linux packages, server binaries, Windows run-7 files; run 6 was cancelled because of runner network failures). One more linker-merged fragment of the protected driver-module name `rustdesk_idd` in the 32-bit binary was added to the allowlist with its reason |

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

Round 6: **28 passed, 0 failed**, with the round-6
`veestadesk-1.5.5.deb` and the round-6 **glibc** server build. The packaged
static (musl) binaries passed the server smoke tests (above) but were
**not** used in the integration test. Since round 6 the host's
configuration file is written **before** the host starts, pointing it at
the test server, so no test client ever tries the built-in server
(`vd.veesta.net`); the `--option` calls that follow still exercise the CLI.
Round 5 (2026-12-18) also passed 28/28 with the round-5 builds.

| Step | Checks |
| --- | --- |
| Server | ID and relay servers listening |
| Host | password set via CLI, ID obtained, public key registered with the ID server, server key confirmed, config in `~/.config/veestadesk` |
| Direct session | session window opens, `secure_connection ok`, hole punch brokered by the ID server, controller shows the host's screen (colour comparison with the host screenshot), controller pointer moves the host pointer |
| Relayed session (`--relay`) | relay server pairs the peers, picture shown |
| Wrong password | no picture, host does not start capture, UI shows "Wrong password" |
| Wrong server key | no picture, client logs `Key mismatch`, server logs `Authentication failed … invalid key` |
| Change ID | `veestadesk --set-id` through the server (round 6: `170414324 -> vdtest-45host`), ID server renamed the peer, host reports the new ID, a session by the new ID shows the host's screen, the old ID no longer reaches the host, another (non-root) user cannot change the ID from the command line ("Installation and administrative privileges required!") |
| Built-in default server | the default ID server **`vd.veesta.net:21116`** and its public key are present as strings in the installed `libveestadesk.so`; no upstream server (`rs-ny`/`rs-sg` hosts) is compiled in. A string search only; no connection to the company server, and no DNS lookup of `vd.veesta.net` by the test |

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
| No fallback to upstream services | integration step 8 (round 6, string search in the installed library); strings of the shipped library (2026-12-17) | no upstream server compiled in; round-6 binary check of all artifacts (branding audit, incl. Windows run 7): 0 unexplained, and no `2.144.25.25` in the Windows binaries |
| Change ID ownership | integration step 7 | a non-root user cannot change the ID from the command line; the server-side UUID/IP check was exercised only on the success path (the host itself) |
| Unprivileged service | deployment test (2026-12-17) | servers run as `veestadesk`, not root |
| Private key protection | server smoke tests (round 6, glibc and packaged static); deployment test (2026-12-17) | `id_ed25519` mode 0600 under the service umask (both); data directory 0750 (deployment test) |
| Self-update trust | unit tests of the update-metadata verifier | pass; no trusted key is compiled in, so every signature check fails closed |

## Interoperability and coexistence

The unmodified upstream client 1.5.5 was installed next to Veesta Desk: the
two packages share no file. The upstream client then opened an encrypted
session to a Veesta Desk host through the Veesta Desk Server and displayed
its screen (`evidence/interop/`). The opposite direction and an upstream
server were not tested. This was done with the builds of 2026-12-17 and has
not been repeated with the round-5 or round-6 builds.

## Screenshots

`screenshots/client-{main,settings,network,server-dialog,about}-{en,fa}.png`,
captured in round 6 with the round-6 Linux build (`logs/screenshots-r6.log`:
12 captured, 0 failed). The script now starts the client with **no server
entered** and inside an **empty network namespace** (`unshare -n`), so the
pictures show what a new user of a stock build sees, while the run cannot
reach the built-in server or anything else:

- `client-main-*`: the artwork of proposal A and the status
  "Connecting to the Veesta Desk network…" (the namespace has no network,
  so the client never gets further).
- `client-network-*`: because the built-in server is in use, the
  "Allow insecure TLS fallback" and "Disable UDP" switches are hidden
  (upstream `using_public_server()` logic, see `KNOWN_ISSUES.md`); only
  "ID/Relay server", "Socks5/Http(s) proxy" and "Use WebSocket" remain.
- `client-server-dialog-*` (new): **Settings → Network → ID/Relay server**
  opens with **all four fields empty** (ID server, Relay server, API server,
  Key) in a build that has the server compiled in — the built-in server is
  an internal default and is not shown to the user.
- `client-about-*`: version, build date, fingerprint, ID, "Privacy
  Statement" and "Website" only (no licence link, no attribution box).

`screenshots/icon-options.png` is a contact sheet of the four artwork
proposals A–D, and `screenshots/icon-preview.png` a rendering of the
rejected round-5 artwork; neither is a screenshot of the running client.
The application does not mirror its layout for Persian (upstream behaviour),
so mixed Latin/Persian lines are laid out left to right.

## Not tested

- **The real company server and DNS.** No test has connected to the server
  at `2.144.25.25`, neither by IP nor as `vd.veesta.net`. Name resolution was checked on
  2026-12-19 (`vd.veesta.net` → `2.144.25.25` after the owner created the
  record; see `KNOWN_ISSUES.md` item 1). Change ID works there only once the
  owner's server runs the `veestadesk-hbbs` from the current package.
- Change ID refusals (wrong UUID or IP, invalid format, ID taken, rate
  limit) and Change ID with several ID servers.
- The packaged static server binaries in the integration test (they passed
  only the server smoke tests); the server deployment test with the round-5
  or round-6 package (last 40/40 on 2026-12-17).
- Interoperability with the upstream client since 2026-12-17.
- An own server entered with an empty Key (falls back to the built-in key;
  `KNOWN_ISSUES.md`), "Use WebSocket" with a host-name server.
- The `<id>@vd` alias and the hidden account pages (no test covers them;
  the About page and the empty server dialog are only seen in the
  screenshots).
- The legacy Sciter UI without the "set up your own server" prompt (not
  compile-checked on Linux in round 6; built only by Windows CI run 7 (run 6
  was cancelled because of runner network failures), where a string search
  finds no such text in `veestadesk.exe`; not run anywhere).
- Anything on Windows beyond the checks the CI workflow runs (32-bit PE
  check, `veestadesk.exe --version`; both passed in run 7, run 6 having
  been cancelled because of runner network failures).
- Anything under a running systemd (units verified with `systemd-analyze`
  and exercised with the units' exact user, umask and arguments).
- RPM installation; Flatpak, AppImage, pacman packages.
- macOS, Android, iOS clients; the server's Windows GUI.
- NAT traversal between different networks, UDP hole punching between hosts,
  IPv6, file transfer, audio, clipboard, multi-monitor, Wayland capture,
  hardware codecs, long-running stability and load.

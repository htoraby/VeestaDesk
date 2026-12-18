# Test Report

Sessions of 2026-12-17, 2026-12-18 (round 5) and 2026-12-19 (rounds 6
and 7). Every result below was observed; raw data is in `logs/` and
`evidence/`. Summary of facts of the first session: `logs/test-facts.txt`;
round-5 logs: `logs/*-r5.log`; round-6 logs: `logs/*-r6.log`; round-7 logs:
`logs/*-r7.log` and `evidence/update/`. The "Run" column says which builds
a result belongs to: suites marked with an earlier round or date were
**not** re-run after the round-7 changes (version 1.5.6, client
self-update, update file service in the server).

## Summary

| Suite | Script | Run | Result |
| --- | --- | --- | --- |
| Client unit tests (Rust) | `scripts/test/run-client-tests.sh` | round 7, `logs/client-tests-r7.log` | hbb_common branding 5 passed, library 298 passed (round 6: 283), scrap 20 passed, clipboard 21 passed, 0 failed (on 2026-12-17 the library run also reported 1 ignored; the later logs record only the passed count) |
| Client unit tests (Flutter) | same | round 7 | 203 passed, 1 skipped (`+203 ~1: All tests passed!`) |
| Server tests, glibc build | `scripts/test/run-server-tests.sh` | round 7, `logs/server-tests-r7.log` | **32 passed, 0 failed** on the glibc build (`target/release`); `cargo test` 9 passed. New checks: `--updates-dir` in the help, TCP 21114 listening, update files served from `./updates`, the update listener answers (404 before a release is published) |
| Server tests, packaged static binaries | `scripts/test/run-server-tests.sh --no-cargo` on `artifacts/server/linux/bin` | round 7, `logs/server-tests-musl-r7.log` | **31 passed, 0 failed** (the `cargo test` check is skipped by `--no-cargo`) |
| Server deployment | `sudo scripts/test/test-server-deploy.sh` | round 7, `logs/server-deploy-r7.log` | **49 passed, 0 failed** on the round-7 server archive (static binaries) — the first run since 2026-12-17 (40/40 then). New: a section "client update files" (`publish-update.sh` publishes a bundle; files owned by `veestadesk`, mode 0644; `latest.json` served on TCP 21114; ranged download of an installer; path traversal on 21114 refused; overwriting a published version refused; `--list`) and "backup leaves out the client update files". No systemd in the container: the units were checked with `systemd-analyze verify` and the servers run as the service user with the units' settings |
| Client ↔ server integration | `sudo scripts/test/integration-test.sh` | round 7, `logs/integration-r7.log` | **28 passed, 0 failed** (round-7 `veestadesk-1.5.6.deb` + round-7 **glibc** server build) |
| Client self-update, end to end | `scripts/test/update-e2e-test.sh` | round 7, `logs/update-e2e-r7.log`, `evidence/update/` | **9 passed, 0 failed**; what it does and does not show: [Self-update](#self-update-end-to-end) |
| Server upgrade script | `scripts/test/test-server-upgrade.sh` | round 7, `logs/server-upgrade-test-r7.log` | **97 passed, 0 failed** in the main session's run, where no Docker daemon was running, so the Docker scenarios did not run (`SKIP`). The sub-agent that wrote the script reported **119 passed, 0 failed** in its own run with a local Docker daemon (reported by that agent; no log of that run is in `logs/`). The systemd and pm2 paths have **never been executed** (the build container has neither) |
| `publish-update.sh` scenarios, update service unit tests | sub-agent's own runs (no log in `logs/`) | round 7 | reported by the sub-agent: `cargo test` 9 passed (8 new), 41 `publish-update.sh` scenarios passed, an end-to-end run on test ports 24 of 25 (the one failure: IPv6 loopback; the container has no IPv6) |
| Interoperability / coexistence | manual, `evidence/interop/` | 2026-12-17 only | passed (one direction), with the builds of that day; not repeated |
| Screenshots | `scripts/test/screenshot-client.sh` | round 7, `logs/screenshots-r7.log` | **12 passed, 0 failed** (10 screenshots captured plus 2 window-title checks); see [Screenshots](#screenshots) |
| Legacy Sciter UI compile check | `cargo check --release --features inline` | round 5 only, `logs/sciter-check-r5.log` | exit 0 (Linux compile check only; nothing run); not repeated in round 6 or 7 |
| Branding audit, sources and artifacts | `scripts/test/branding-audit.py --artifacts artifacts` | rounds 6 and 7, `logs/branding-audit-r6.log`, `logs/branding-audit-r7.log` | round 6: **PASS, 0 unexplained** with all round-6 artifacts (Linux packages, server binaries, Windows run-7 files). Round 7 (`logs/branding-audit-r7.log`): **PASS, 0 unexplained** with all round-7 artifacts (Linux 1.5.6 packages, server binaries, Windows run-8 files) |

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

Round 7: **28 passed, 0 failed**, with the round-7
`veestadesk-1.5.6.deb` and the round-7 **glibc** server build. The packaged
static (musl) binaries passed the server smoke tests and the deployment
test (above) but were **not** used in the integration test. Since round 6
the host's configuration file is written **before** the host starts,
pointing it at the test server, so no test client ever tries the built-in
server (`vd.veesta.net`); the `--option` calls that follow still exercise
the CLI. Rounds 5 and 6 also passed 28/28 with their builds.

| Step | Checks |
| --- | --- |
| Server | ID and relay servers listening |
| Host | password set via CLI, ID obtained, public key registered with the ID server, server key confirmed, config in `~/.config/veestadesk` |
| Direct session | session window opens, `secure_connection ok`, hole punch brokered by the ID server, controller shows the host's screen (colour comparison with the host screenshot), controller pointer moves the host pointer |
| Relayed session (`--relay`) | relay server pairs the peers, picture shown |
| Wrong password | no picture, host does not start capture, UI shows "Wrong password" |
| Wrong server key | no picture, client logs `Key mismatch`, server logs `Authentication failed … invalid key` |
| Change ID | `veestadesk --set-id` through the server (round 7: `170414324 -> vdtest-33host`), ID server renamed the peer, host reports the new ID, a session by the new ID shows the host's screen, the old ID no longer reaches the host, another (non-root) user cannot change the ID from the command line ("Installation and administrative privileges required!") |
| Built-in default server | the default ID server **`vd.veesta.net:21116`** and its public key are present as strings in the installed `libveestadesk.so`; no upstream server (`rs-ny`/`rs-sg` hosts) is compiled in. A string search only; no connection to the company server, and no DNS lookup of `vd.veesta.net` by the test |

Evidence: `evidence/integration/results.txt`, `session-direct.png`,
`session-relay.png`, `session-wrong-password.png`, `session-wrong-key.png`,
`session-new-id.png`, `session-old-id.png`, client and server logs (keys and
passwords redacted).

## Self-update end to end

`scripts/test/update-e2e-test.sh`, round 7: **9 passed, 0 failed**
(`logs/update-e2e-r7.log`, `evidence/update/`).

Set-up: a private network namespace in which `vd.veesta.net` points to a
local Veesta Desk ID server (round-7 build). A bundle for version **1.5.7**
was made with `scripts/release/make-update-bundle.sh`, signed with the real
release key; it contains the run-7 1.5.5 Windows installers only as
stand-in files under 1.5.7 names. The stock **1.5.6 Linux client** (round-7
`.deb`, nothing configured) runs against it.

| Case | Checks |
| --- | --- |
| A newer signed release is published | `publish-update.sh` accepted the bundle; the server answers `latest.json` → 1.5.7 on TCP 21114 and serves the signature sidecar; the client asked for `latest.json` by **GET** and sent **no POST** (no device information); the client shows "There is a new version of Veesta Desk available (1.5.7)" with a **Download** button (`client-offered.png`) |
| `latest.json` points to a host outside the release tree | the client fetched it and shows **no** notice (`client-foreign.png`) |
| `latest.json` offers the running version | **no** notice (`client-same.png`) |

The notice is detected by the colour of the notice area (logged in
`update-e2e-r7.log`); the screenshots show the result.

**Not tested anywhere:** downloading and installing an update (Windows and
macOS only; it cannot run on Linux, which shows a notice and a download
link only); the Windows builds of this code (compiled by CI run 8, not run); the real
server, which has not been updated yet; reachability of TCP 21114 on the
real server. The metadata signature check, the release-URL prefix check
and the download size/SHA-256 check have unit tests that are part of the
library run on Linux (298 passed; `src/update_metadata_tests.rs`,
`src/updater/download/tests.rs`, `src/common.rs`); the Windows-only
install code (`src/platform/windows/verified_update*`) was not compiled or
run here. A sub-agent reviewed every install path and reported no path
that runs an unverified download; that is a review, not an installation.

## Security-relevant checks

| Property | How it was checked | Result |
| --- | --- | --- |
| Server key enforcement | client with a different key | rejected |
| Password authentication | wrong password | rejected, no capture started |
| Encrypted channel | `secure_connection ok`, UI shield | present for direct and relayed sessions |
| No fallback to upstream services | integration step 8 (round 7, string search in the installed library); strings of the shipped library (2026-12-17) | no upstream server compiled in; last binary check of all artifacts: round 6 (branding audit, incl. Windows run 7), 0 unexplained, and no `2.144.25.25` in the Windows binaries; round 7: branding audit with all round-7 artifacts incl. Windows run 8, **PASS, 0 unexplained** (`logs/branding-audit-r7.log`) |
| Change ID ownership | integration step 7 | a non-root user cannot change the ID from the command line; the server-side UUID/IP check was exercised only on the success path (the host itself) |
| Unprivileged service | deployment test (round 7) | servers run as `veestadesk`, not root; published update files owned by `veestadesk`, mode 0644 |
| Private key protection | server smoke tests (round 7, glibc and packaged static); deployment test (round 7); upgrade-script test (round 7) | `id_ed25519` mode 0600 under the service umask; data directory 0750; backups mode 0600 (`backup.sh`) / 0700 directory (upgrade script); the upgrade test checks that the private key never appears in any output or log |
| Update file service | deployment test (round 7) | path traversal on TCP 21114 refused; read-only service; a published version cannot be overwritten without `--replace` |
| Self-update trust | library unit tests (round 7); update end-to-end test (round 7) | the client trusts only metadata signed with the compiled-in release key (`2026-ed25519-main`) and release URLs exactly under the compiled-in base; in the end-to-end test a `latest.json` pointing to a foreign host was ignored. Download and installation were not exercised (Windows/macOS only) |
| No device information in the update check | update end-to-end test (round 7) | the client uses GET; no POST observed |

## Interoperability and coexistence

The unmodified upstream client 1.5.5 was installed next to Veesta Desk: the
two packages share no file. The upstream client then opened an encrypted
session to a Veesta Desk host through the Veesta Desk Server and displayed
its screen (`evidence/interop/`). The opposite direction and an upstream
server were not tested. This was done with the builds of 2026-12-17 and has
not been repeated with the round-5, round-6 or round-7 builds.

## Screenshots

`screenshots/client-{main,settings,network,server-dialog,about}-{en,fa}.png`,
captured in round 7 with the round-7 (1.5.6) Linux build
(`logs/screenshots-r7.log`: 12 passed, 0 failed — 10 screenshots plus a
"main window titled 'Veesta Desk'" check per language). Because of the
empty network namespace no update check can succeed, so no update notice
appears in these pictures. The script starts the client with **no server
entered** and inside an **empty network namespace** (`unshare -n`), so the
pictures show what a new user of a stock build sees, while the run cannot
reach the built-in server or anything else:

- `client-main-*`: the artwork of proposal A (chosen by the owner on
  2026-12-19) and the status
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
  record). **Nothing was changed on that server** (the build environment
  cannot open SSH connections): Change ID and the update files work there
  only once the owner has run `scripts/release/server-upgrade.sh` on it,
  opened TCP 21114 and published a bundle (`KNOWN_ISSUES.md` items 1-3).
  Reachability of TCP 21114 on the real server is untested.
- **Downloading and installing an update** (Windows and macOS only) and the
  Windows builds of the self-update code: compiled by CI run 8 (both jobs
  succeeded), never run; installation untested anywhere. The real 1.5.6
  update bundle was made from the run-8 installers; its signature was
  verified against the public key compiled into the clients and the
  server's `publish-update.sh` accepted it (with `--sha256`) in a staging
  directory, but it has not been published on the real server, so no
  client has fetched it.
- `server-upgrade.sh` under systemd or pm2 (never executed; the container
  has neither) and, in the main session's run, under Docker (no daemon).
  It has never been run on the real server.
- Change ID refusals (wrong UUID or IP, invalid format, ID taken, rate
  limit) and Change ID with several ID servers.
- The packaged static server binaries in the integration test (they passed
  the server smoke tests and the deployment test).
- Interoperability with the upstream client since 2026-12-17.
- An own server entered with an empty Key (falls back to the built-in key;
  `KNOWN_ISSUES.md`), "Use WebSocket" with a host-name server.
- The `<id>@vd` alias and the hidden account pages (no test covers them;
  the About page and the empty server dialog are only seen in the
  screenshots).
- The legacy Sciter UI without the "set up your own server" prompt (not
  compile-checked on Linux since round 5; built only by Windows CI run 7,
  where a string search finds no such text in `veestadesk.exe`; not run
  anywhere). Its round-7 code (update path without unverified download)
  was built by run 8 (both jobs succeeded), not run anywhere.
- Anything on Windows beyond the checks the CI workflow runs (32-bit PE
  check, `veestadesk.exe --version`; both passed in run 7 for 1.5.5 and
  in run 8 for 1.5.6). The files are unsigned (no Authenticode).
- Anything under a running systemd (units verified with `systemd-analyze`
  and exercised with the units' exact user, umask and arguments).
- IPv6 (the container has none; the one failing case of the sub-agent's
  end-to-end run of the update service was IPv6 loopback).
- RPM installation; Flatpak, AppImage, pacman packages.
- macOS, Android, iOS clients; the server's Windows GUI.
- NAT traversal between different networks, UDP hole punching between hosts,
  IPv6, file transfer, audio, clipboard, multi-monitor, Wayland capture,
  hardware codecs, long-running stability and load.

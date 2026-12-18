# Known Issues and Limitations

State after round 7 (2026-12-19), product version 1.5.6.

## Actions needed from the owner on the company server

Nothing was changed on the company server from the build environment: the
owner asked for it to be updated over SSH, but the build environment can
only make HTTPS requests through a proxy and cannot open SSH connections.
**Until items 1-3 are done, Change ID does not work against the company
server and no update files are served.**

1. **Run the upgrade script on the server.** Copy
   `artifacts/server/linux/server-upgrade.sh` and
   `veestadesk-server-1.1.16-linux-x86_64.tar.gz` to the server and run
   `sudo bash server-upgrade.sh --dry-run`, then without `--dry-run`. It
   detects what runs now, keeps the server's key pair and peer database,
   refuses if the key differs from the one compiled into the clients, and
   rolls back if anything fails after the old server was stopped. Tested
   only in the build container: 97 passed, 0 failed in the main session's
   run (no Docker daemon, so the Docker cases did not run); the sub-agent
   that wrote it reported 119 passed, 0 failed with a local Docker daemon.
   **The systemd and pm2 paths have never been executed** (the container
   has neither), and it has never run on the real server: use `--dry-run`
   first and read the plan. Back up `id_ed25519` beforehand regardless: if
   the server's private key is lost, every shipped client rejects the
   reinstalled server ("Key mismatch").
2. **Open TCP 21114** (ID port − 2) in the server's firewall and any
   provider firewall. `veestadesk-hbbs` serves the client update files
   there; the script does not touch firewalls. Reachability of 21114 on the
   real server has not been tested.
3. **Publish the 1.5.6 update bundle** with
   `sudo /opt/veestadesk-server/deploy/publish-update.sh
   veestadesk-update-bundle-1.5.6.tar.gz`. The bundle is made from the
   Windows CI run-8 installers and is ready in
   `artifacts/updates/` (65,341,193 bytes, SHA-256 in the `.sha256` file
   next to it); it was accepted by `publish-update.sh` in a staging
   directory only and has **not** been published on the real server.
4. **Keep the release signing key safe and backed up.** At the owner's
   request ("Claude creates it") the Ed25519 release key was created in
   this session. Its public half is compiled into every client (key id
   `2026-ed25519-main`, `hbb_common/src/branding.rs`); the secret half was
   handed to the owner in the chat and is **not** stored in the repository
   or the build environment's files. Future releases cannot be signed
   without it: if it is lost, clients in the field can no longer be updated
   automatically and have to be reinstalled by hand with a build that
   carries a new key. If it leaks, an attacker who can also reach the
   clients' network path or the server can offer signed malicious updates.
   `scripts/release/make-update-bundle.sh` reads it from the environment
   (`VEESTADESK_UPDATE_ED25519_SEED`) only.
5. **Installations of 1.5.5 must be upgraded by hand once.** Clients only
   update to a higher version, and 1.5.6 is the first release that contains
   the update settings; 1.5.5 installations never ask the server.

Also for the owner, on the company website rather than the server: the
"Download" button of the new-version notice on Linux, on portable Windows and
in the 32-bit (legacy UI) client opens `https://www.veesta.com/download`
(build-time `VEESTADESK_DOWNLOAD_URL`). Only an installed 64-bit Windows
client updates itself from the notice; the 32-bit client installs updates by
itself only when its "Auto update" option is on. Make sure that page exists
and offers the current packages, or links to the release page on the update
server (`http://vd.veesta.net:21114/updates/releases/tag/<version>`). Whether
the page exists was not checked. Two leftovers to tidy in the next release
(they do not affect behaviour): `veestadesk-utils doctor` still labels port
21114 "API", and a comment in the Flutter settings page still names the old
update variables.

## Decisions and other actions needed from the owner

6. **DNS record `vd.veesta.net` → `2.144.25.25`: created by the owner, keep it.**
   Since round 6 the built-in server is addressed by host name:
   `vd.veesta.net:21116` (ID), `vd.veesta.net:21117` (relay), and since
   round 7 `http://vd.veesta.net:21114/updates` (update files), same public
   key as before. A first check from the build environment on 2026-12-19
   returned `62.210.16.61` (the domain's wildcard record, a web host); a
   later check the same day returned `2.144.25.25`, i.e. the owner had
   created the record. Stock clients depend on it: if it is removed the
   wildcard answer returns and they contact the wrong machine. Only name
   resolution was checked. Check with `dig +short vd.veesta.net`. With the
   host name, moving the server later needs only a DNS change, not new
   clients.
7. **Company server built in, never tested.** No client has connected to
   the real server, neither by IP (round 5) nor by name (rounds 6 and 7).
8. **Legal identity.** Company name "Veesta" and contact `info@veesta.com`
   were derived from the domain; confirm them. `VEESTADESK_SOURCE_URL` (where
   the corresponding source is offered, required by AGPL-3.0) is not set.
9. **About page without licence notice (owner decision).** At the owner's
   request (2026-12-18) the About pages no longer show the link
   "Open-source licenses: RustDesk (AGPL-3.0)" and the box with the
   derivative-work notice and upstream copyright. The licence texts and
   NOTICE are still shipped in the packages and the source. With the notice
   gone, nothing in the running application tells users where the source
   is. **Recommendation:** set `VEESTADESK_SOURCE_URL` in release builds, so
   the About page shows a "Source code" link, and have the decision reviewed
   by counsel (`documentation/LICENSE_COMPLIANCE.md` §4).
10. **`sciter.dll` in the 32-bit Windows build.** The job `build-windows-x86`
    downloads the proprietary third-party `sciter.dll` and ships it in the
    package (as upstream does). The owner must confirm Sciter's
    redistribution terms (and have shipping it with an AGPL-3.0 program
    reviewed) before distributing that build.
11. **Repository hosting.** Client, server and the `hbb_common` fork exist only
    as bundles in this repository. Hosting needs three sibling repositories
    (the submodule URL is the relative `../hbb_common`).

Resolved in round 7: **artwork** — the owner chose proposal A (white "VD"
monogram on a blue → cyan tile), which was already applied to the masters
and the builds (`documentation/BRANDING_GUIDE.md` §7.1).

## Self-update

12. **Updates travel over plain HTTP.** The client fetches
    `http://vd.veesta.net:21114/updates/latest.json` and the release files
    over plain HTTP. Integrity does not depend on the transport: the
    metadata must carry an Ed25519 signature that verifies with the
    compiled-in release key, every release URL must lie exactly under the
    compiled-in base, and the installer must match the signed size and
    SHA-256 before it is run (`UpdateReleaseBase` in
    `veestadesk/src/common.rs`). But an attacker on the network path can
    see that a client checks for updates, and can **delay or withhold**
    updates (or replay an older signed `latest.json`; clients never install
    a version that is not higher than their own). Optional later hardening:
    serve the update tree over HTTPS (for example behind a reverse proxy
    with a certificate for `vd.veesta.net`) and build clients with an
    `https://` base.
13. **Download and installation of an update are untested.** Self-install
    exists on Windows and macOS only; it cannot run on Linux, where the
    client shows a notice with a download link. The end-to-end test
    (`TEST_REPORT.md`, 9/9) shows the notice on Linux in a private network
    namespace with a stand-in 1.5.7 release; it did not download or install
    anything. A sub-agent reviewed every install path and reported no path
    that executes an unverified download (unreachable legacy-UI code that
    would have downloaded without verification was removed); that is a
    review, not a test. The Windows builds of this code compiled in CI
    run 8; they have not been run.
14. The update check sends no device information (GET of `latest.json`;
    upstream POSTed OS, architecture and fingerprint). The server's access
    log still records the client's IP address and request time.
15. GitHub Releases remain usable as a build-time shorthand
    (`VEESTADESK_UPDATE_GITHUB_REPO`); release builds use the company
    server, as the owner chose.

## Platforms

16. **Windows client: built, not tested on Windows.** The `.exe`, `.msi` and
    portable zip are produced on a GitHub Actions Windows runner and
    `veestadesk.exe --version` runs there, but nothing was installed or used:
    installer, service, shortcuts, URL handler, drivers, remote sessions,
    self-update and coexistence with RustDesk on Windows are untested.
    Windows SmartScreen will warn because the files are unsigned. The files
    currently in `artifacts/client/windows/` are from CI run 8 (round-7
    sources, **version 1.5.6 with the update settings**).
17. **32-bit Windows uses the older Sciter UI.** Flutter has no 32-bit
    Windows target, so the x86 build uses the legacy Sciter interface, which
    has fewer features than the Flutter UI and looks different. On Linux its
    code path was only compile-checked in round 5 (`cargo check --release
    --features inline`, exit 0; not repeated since); its Windows build
    succeeded in CI runs 5, 7 and 8 (round 7); it has not been run
    anywhere.
18. Windows shell objects use the identifier form (`VeestaDesk.lnk`,
    Add/Remove Programs "VeestaDesk", service "VeestaDesk Service", printer
    "VeestaDesk Printer"). They are consistent, but not the display form;
    changing them needs a Windows test environment. No code signing.
19. macOS, Android, iOS: not built. The Xcode projects still carry the
    upstream Apple team id; signing, notarisation, provisioning and an
    Android release keystore are needed.
20. Server Windows GUI (`veestadesk-server/ui`): adapted to the renamed
    binaries by inspection, not compiled; `ui/Cargo.lock` has a stale entry.
21. Tests that exist only for Windows or macOS were not run.

## Client

22. **Own server with an empty Key uses the built-in key.** If a user enters
    their own ID server but leaves **Key** empty, the client falls back to
    the built-in public key (`get_key()` in `veestadesk/src/common.rs`,
    `secure_connection` in `src/client.rs`; upstream behaviour, unchanged),
    which does not match any other server, so the secure connection through
    that server fails. Users who use their own server must enter that server's key
    too.
23. **"Use WebSocket" with a host-name server is untested.** With a server
    given by host name, the client's "Use WebSocket" mode connects to
    `ws://<host>/ws/id` on port 80 (upstream `check_ws()`), which needs a
    reverse proxy in front of the server. Not tested. (See also item 33: the open-source server
    does not accept registration over TCP/WebSocket.)
24. **The built-in server counts as the "public server".** Upstream logic
    (`using_public_server()` in `veestadesk/src/common.rs`) treats "no ID
    server entered by the user" as using the vendor's public server. While
    the built-in server is used, the "Disable UDP" and TLS-fallback switches
    are hidden (visible in `screenshots/client-network-*.png`) and custom
    image quality above 100 is capped.
25. **Change ID with several ID servers is not atomic.** The request goes to
    every listed ID server; if some accept and others refuse, the accepted
    changes are not rolled back.
26. Linux packages need glibc ≥ 2.38 (built on Ubuntu 24.04).
27. Against the open-source server the client logs warnings for failed
    requests to `http://<server>:21114/api/…` (the upstream commercial
    server's API). Upstream behaviour, harmless. Since round 7
    `veestadesk-hbbs` listens on 21114 for the update files, so these
    requests now get "404 Not Found" instead of a refused connection. Since
    2026-12-18 the account pages (login, address book, device groups) are
    hidden unless an API server is configured.
28. Hosts under `veesta.com` are treated as the vendor's hosted service by
    `is_public()` in `src/common.rs` (API calls skipped, some defaults
    changed). The built-in server `vd.veesta.net` is under `veesta.net`, so
    this is not triggered; review it before ever choosing a `veesta.com`
    server name.
29. The layout is not mirrored for right-to-left languages (upstream).
30. The legacy (32-bit Sciter) UI no longer shows "For faster connection,
    please set up your own server" (owner's request, 2026-12-19; the
    translation key was removed from all languages). Compiled into the
    Windows x86 build of CI run 7 (the text is absent from `veestadesk.exe`
    by string search); not seen running.

## Server

31. Based on 1.1.16; 27 unreleased upstream commits (several hardening) are
    not included. Upstream 1.1.16 writes the private key with the process
    umask; mitigated by `UMask=0077` in the units and a 0750 data directory.
32. **The update file service is read-only static file serving** on TCP
    21114 from `<data dir>/updates` (`--updates-dir`, `none` disables it).
    The deployment test checks that path traversal is refused and that
    `publish-update.sh` refuses to overwrite a published version. There is
    no rate limit or TLS on that port. `backup.sh` leaves `updates/` out by
    default (the bundles can be republished).
33. **No TCP-only registration.** The open-source server (and Veesta Desk
    Server) does not accept key registration over TCP, so clients that use a
    proxy, "Use WebSocket" or "Disable UDP" cannot register with it.
34. **Change ID relies on machine UUID + last registered IP.** A request is
    accepted when it presents the UUID stored for the old ID and comes from
    the address the device last registered from. Devices behind the same NAT
    address that know each other's UUID are therefore not distinguished. The
    UUID is not public, but it is the only secret in this check.
35. systemd units were never started by systemd (none in the build
    container); the same applies to the upgrade script's systemd and pm2
    paths (item 1).
36. The relay and ID servers treat loopback connections as an admin console
    (upstream): relayed sessions cannot be tested over 127.0.0.1.
37. Docker and Kubernetes files are unmodified upstream files and do not match
    the renamed binaries. Deferred by the owner.
38. The packaged static (musl) server binaries of round 7 passed the server
    smoke tests (31/31, `--no-cargo`) and, inside the release archive, the
    deployment test (49/49, `logs/server-deploy-r7.log`; first run since
    2026-12-17), but the integration test still ran on the glibc build.
    IPv6 is untested (the container has none).

## Packaging and licensing

39. RPMs were built but not installed; Flatpak, AppImage and pacman packages
    were not built.
40. No combined third-party licence notice for the Rust crates and native
    libraries is generated yet.
41. Artifacts are unsigned; the bundled OpenSSL embeds its build path.
42. Branding audit: last run in round 7 with all round-7 artifacts (Linux
    1.5.6 packages, server binaries, Windows run-8 files): PASS, 0
    unexplained (`logs/branding-audit-r7.log`).

## Process

43. A product build must not share compiled OpenSSL with an upstream baseline
    build (see `BUILD_REPORT.md`, error 7); `cargo clean -p openssl-sys` when
    switching.
44. Fixtures derived from renamed strings (digests, lengths) are not updated
    by the rebranding tool; the unit tests catch them on Linux only.
45. A release offered to clients must have a higher version than they run
    (`scripts/release/set-version.sh`); a rebuilt installer under an
    already published version is not offered again.

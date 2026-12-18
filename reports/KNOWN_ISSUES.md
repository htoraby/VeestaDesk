# Known Issues and Limitations

## Decisions and actions needed from the owner

1. **DNS record `vd.veesta.net` → `2.144.25.25`: created by the owner, keep it.**
   Since round 6 (2026-12-19) the built-in server is addressed by host
   name: `vd.veesta.net:21116` (ID) and `vd.veesta.net:21117` (relay), same
   public key as before. A first check from the build environment on
   2026-12-19 returned `62.210.16.61` (the domain's wildcard record, a web
   host); a later check the same day returned `2.144.25.25`, i.e. the owner
   had created the record. Stock clients depend on it: if it is removed the
   wildcard answer returns and they contact the wrong machine. Only name
   resolution was checked; no connection to the server was made from here
   (see item 2). Check with `dig +short vd.veesta.net`.
2. **Company server built in, never tested.** No client has connected to
   the real server, neither by IP (round 5) nor by name (round 6). Change
   ID works there only once it runs the `veestadesk-hbbs` from the current
   server package. Back up its private key (`id_ed25519`): if it is lost,
   every shipped client rejects the reinstalled server ("Key mismatch").
   The owner asked for the server to be updated over SSH; the build
   environment cannot open SSH connections (only HTTPS through a proxy), so
   a script, `scripts/release/server-upgrade.sh`, is being prepared for the
   owner to run on the server. **The server has not been updated yet.**
   With the host name, moving the server later needs only a DNS change, not
   new clients (this replaces the round-5 issue "a compiled-in IP address
   cannot be changed without new clients").
3. **Artwork: owner to choose.** The "V cut out of a D" icon of 2026-12-18
   was rejected by the owner on 2026-12-19. Four proposals A–D are in
   `branding/options/` (contact sheet `screenshots/icon-options.png`).
   Proposal A (white "VD" monogram on a blue → cyan tile) is applied to the
   masters and to all round-6 builds **pending the owner's choice**; it is
   not approved as official artwork. Switching: `documentation/BRANDING_GUIDE.md` §7.1.
4. **Legal identity.** Company name "Veesta" and contact `info@veesta.com`
   were derived from the domain; confirm them. `VEESTADESK_SOURCE_URL` (where
   the corresponding source is offered, required by AGPL-3.0) is not set.
5. **About page without licence notice (owner decision).** At the owner's
   request (2026-12-18) the About pages no longer show the link
   "Open-source licenses: RustDesk (AGPL-3.0)" and the box with the
   derivative-work notice and upstream copyright. The licence texts and
   NOTICE are still shipped in the packages and the source. With the notice
   gone, nothing in the running application tells users where the source
   is. **Recommendation:** set `VEESTADESK_SOURCE_URL` in release builds, so
   the About page shows a "Source code" link, and have the decision reviewed
   by counsel (`documentation/LICENSE_COMPLIANCE.md` §4).
6. **`sciter.dll` in the 32-bit Windows build.** The job `build-windows-x86`
   downloads the proprietary third-party `sciter.dll` and ships it in the
   package (as upstream does). The owner must confirm Sciter's
   redistribution terms (and have shipping it with an AGPL-3.0 program
   reviewed) before distributing that build.
7. **Repository hosting.** Client, server and the `hbb_common` fork exist only
   as bundles in this repository. Hosting needs three sibling repositories
   (the submodule URL is the relative `../hbb_common`).

## Platforms

8. **Windows client: built, not tested on Windows.** The `.exe`, `.msi` and
   portable zip are produced on a GitHub Actions Windows runner and
   `veestadesk.exe --version` runs there, but nothing was installed or used:
   installer, service, shortcuts, URL handler, drivers, remote sessions and
   coexistence with RustDesk on Windows are untested. Windows SmartScreen
   will warn because the files are unsigned. The files currently in
   `artifacts/client/windows/` are from CI run 7 (round-6 sources: host-name
   default, artwork A; run 6 was cancelled because of runner network
   failures); both jobs succeeded and the files contain no `2.144.25.25`.
9. **32-bit Windows uses the older Sciter UI.** Flutter has no 32-bit
   Windows target, so the x86 build uses the legacy Sciter interface, which
   has fewer features than the Flutter UI and looks different. On Linux its
   code path was only compile-checked in round 5 (`cargo check --release
   --features inline`, exit 0; not repeated in round 6); its Windows build
   succeeded in CI run 5 and, from round-6 sources, in run 7 (run 6 was
   cancelled because of runner network failures); it has not been run
   anywhere.
10. Windows shell objects use the identifier form (`VeestaDesk.lnk`,
    Add/Remove Programs "VeestaDesk", service "VeestaDesk Service", printer
    "VeestaDesk Printer"). They are consistent, but not the display form;
    changing them needs a Windows test environment. No code signing.
11. macOS, Android, iOS: not built. The Xcode projects still carry the
    upstream Apple team id; signing, notarisation, provisioning and an
    Android release keystore are needed.
12. Server Windows GUI (`veestadesk-server/ui`): adapted to the renamed
    binaries by inspection, not compiled; `ui/Cargo.lock` has a stale entry.
13. Tests that exist only for Windows or macOS were not run.

## Client

14. **Own server with an empty Key uses the built-in key.** If a user enters
    their own ID server but leaves **Key** empty, the client falls back to
    the built-in public key (`get_key()` in `veestadesk/src/common.rs`,
    `secure_connection` in `src/client.rs`; upstream behaviour, unchanged),
    which does not match any other server, so the secure connection through
    that server fails. Users who use their own server must enter that server's key
    too.
15. **"Use WebSocket" with a host-name server is untested.** With a server
    given by host name, the client's "Use WebSocket" mode connects to
    `ws://<host>/ws/id` on port 80 (upstream `check_ws()`), which needs a
    reverse proxy in front of the server. Not tested. (See also item 25: the open-source server
    does not accept registration over TCP/WebSocket.)
16. **The built-in server counts as the "public server".** Upstream logic
    (`using_public_server()` in `veestadesk/src/common.rs`) treats "no ID
    server entered by the user" as using the vendor's public server. While
    the built-in server is used, the "Disable UDP" and TLS-fallback switches
    are hidden (visible in `screenshots/client-network-*.png`, round 6) and
    custom image quality above 100 is capped.
17. **Change ID with several ID servers is not atomic.** The request goes to
    every listed ID server; if some accept and others refuse, the accepted
    changes are not rolled back.
18. Self-update is off. Enabling it needs a release repository, a signing key
    and an update endpoint (`VEESTADESK_UPDATE_*`). The owner has asked for
    client self-update; it is **not implemented yet** and waits for the
    owner's decisions on where releases are hosted and who holds the
    signing key.
19. Linux packages need glibc ≥ 2.38 (built on Ubuntu 24.04).
20. Against the open-source server the client logs warnings for failed
    requests to `http://<server>:21114/api/…` (the upstream commercial
    server's API). Upstream behaviour, harmless. Since 2026-12-18 the account
    pages (login, address book, device groups) are hidden unless an API
    server is configured.
21. Hosts under `veesta.com` are treated as the vendor's hosted service by
    `is_public()` in `src/common.rs` (API calls skipped, some defaults
    changed). The built-in server `vd.veesta.net` is under `veesta.net`, so
    this is not triggered; review it before ever choosing a `veesta.com`
    server name.
22. The layout is not mirrored for right-to-left languages (upstream).
23. The legacy (32-bit Sciter) UI no longer shows "For faster connection,
    please set up your own server" (owner's request, 2026-12-19; the
    translation key was removed from all languages). Only compiled into the
    round-6 Windows x86 build (CI run 7; the text is absent from
    `veestadesk.exe` by string search); not seen running.

## Server

24. Based on 1.1.16; 27 unreleased upstream commits (several hardening) are
    not included. Upstream 1.1.16 writes the private key with the process
    umask; mitigated by `UMask=0077` in the units and a 0750 data directory.
25. **No TCP-only registration.** The open-source server (and Veesta Desk
    Server) does not accept key registration over TCP, so clients that use a
    proxy, "Use WebSocket" or "Disable UDP" cannot register with it.
26. **Change ID relies on machine UUID + last registered IP.** A request is
    accepted when it presents the UUID stored for the old ID and comes from
    the address the device last registered from. Devices behind the same NAT
    address that know each other's UUID are therefore not distinguished. The
    UUID is not public, but it is the only secret in this check.
27. systemd units were never started by systemd (none in the build container).
28. The relay and ID servers treat loopback connections as an admin console
    (upstream): relayed sessions cannot be tested over 127.0.0.1.
29. Docker and Kubernetes files are unmodified upstream files and do not match
    the renamed binaries. Deferred by the owner.
30. The packaged static (musl) server binaries of round 6 passed the server
    smoke tests (27/27, run with `--no-cargo`, `logs/server-tests-musl-r6.log`),
    but the integration test still ran on the glibc build, and the
    deployment test was last run on 2026-12-17.

## Packaging and licensing

31. RPMs were built but not installed; Flatpak, AppImage and pacman packages
    were not built.
32. No combined third-party licence notice for the Rust crates and native
    libraries is generated yet.
33. Artifacts are unsigned; the bundled OpenSSL embeds its build path.
34. Branding audit re-run for round 6 with all round-6 artifacts (Linux
    packages, server binaries, Windows run-7 files): PASS, 0 unexplained
    (`logs/branding-audit-r6.log`). One more linker-merged fragment of the
    protected driver-module name `rustdesk_idd` in the 32-bit binary was
    added to the allowlist with its reason.

## Process

35. A product build must not share compiled OpenSSL with an upstream baseline
    build (see `BUILD_REPORT.md`, error 7); `cargo clean -p openssl-sys` when
    switching.
36. Fixtures derived from renamed strings (digests, lengths) are not updated
    by the rebranding tool; the unit tests catch them on Linux only.

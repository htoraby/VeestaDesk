# Known Issues and Limitations

## Decisions needed from the owner

1. **Company server compiled in, not yet tested.** Since 2026-12-18 every
   stock build uses `2.144.25.25:21116` (relay `:21117`) and its public key
   while Settings → Network is empty. No test has connected to that server.
   Change ID works there only once it runs the `veestadesk-hbbs` from
   today's server package. Back up its private key (`id_ed25519`): if it is
   lost, every shipped client rejects the reinstalled server ("Key
   mismatch").
2. **Placeholder artwork.** The icon and logos (new placeholder mark of
   2026-12-18, `screenshots/icon-preview.png`) are temporary. Replace the
   masters in `branding/` and run `scripts/branding/generate-assets.py`.
3. **Legal identity.** Company name "Veesta" and contact `info@veesta.com`
   were derived from the domain; confirm them. `VEESTADESK_SOURCE_URL` (where
   the corresponding source is offered, required by AGPL-3.0) is not set.
4. **About page without licence notice (owner decision).** At the owner's
   request (2026-12-18) the About pages no longer show the link
   "Open-source licenses: RustDesk (AGPL-3.0)" and the box with the
   derivative-work notice and upstream copyright. The licence texts and
   NOTICE are still shipped in the packages and the source. With the notice
   gone, nothing in the running application tells users where the source
   is. **Recommendation:** set `VEESTADESK_SOURCE_URL` in release builds, so
   the About page shows a "Source code" link, and have the decision reviewed
   by counsel (`documentation/LICENSE_COMPLIANCE.md` §4).
5. **`sciter.dll` in the 32-bit Windows build.** The job `build-windows-x86`
   downloads the proprietary third-party `sciter.dll` and ships it in the
   package (as upstream does). The owner must confirm Sciter's
   redistribution terms (and have shipping it with an AGPL-3.0 program
   reviewed) before distributing that build.
6. **Repository hosting.** Client, server and the `hbb_common` fork exist only
   as bundles in this repository. Hosting needs three sibling repositories
   (the submodule URL is the relative `../hbb_common`).

## Platforms

7. **Windows client: built, not tested on Windows.** The `.exe`, `.msi` and portable zip were produced on a GitHub Actions Windows runner and `veestadesk.exe --version` ran there, but nothing was installed or used: installer, service, shortcuts, URL handler, drivers, remote sessions and coexistence with RustDesk on Windows are untested. Windows SmartScreen will warn because the files are unsigned. The files in `artifacts/client/windows/` are from run 5 (new icon, built-in server; x64 and 32-bit).
8. **32-bit Windows uses the older Sciter UI.** Flutter has no 32-bit
   Windows target, so the x86 build uses the legacy Sciter interface, which
   has fewer features than the Flutter UI and looks different. On Linux its
   code path was only compile-checked (`cargo check --release --features
   inline`, exit 0); its Windows build succeeded in CI run 5 and it has not
   been run anywhere.
9. Windows shell objects use the identifier form (`VeestaDesk.lnk`,
   Add/Remove Programs "VeestaDesk", service "VeestaDesk Service", printer
   "VeestaDesk Printer"). They are consistent, but not the display form;
   changing them needs a Windows test environment. No code signing.
10. macOS, Android, iOS: not built. The Xcode projects still carry the
    upstream Apple team id; signing, notarisation, provisioning and an
    Android release keystore are needed.
11. Server Windows GUI (`veestadesk-server/ui`): adapted to the renamed
    binaries by inspection, not compiled; `ui/Cargo.lock` has a stale entry.
12. Tests that exist only for Windows or macOS were not run.

## Client

13. **The built-in server counts as the "public server".** Upstream logic
    (`using_public_server()` in `veestadesk/src/common.rs`) treats "no ID
    server entered by the user" as using the vendor's public server. While
    the built-in server is used, the "Disable UDP" and TLS-fallback switches
    are hidden and custom image quality above 100 is capped.
14. **An IP address is compiled in.** It cannot be changed without shipping
    new clients; a DNS name is recommended before wide distribution. If a
    name under `veesta.com` is chosen, `is_public()` in `src/common.rs`
    changes some defaults for it (UDP/IPv6 hole punching and WebRTC on, API
    heartbeat and audit calls skipped); review that first, or use a name
    outside that domain.
15. **Change ID with several ID servers is not atomic.** The request goes to
    every listed ID server; if some accept and others refuse, the accepted
    changes are not rolled back.
16. Self-update is off. Enabling it needs a release repository, a signing key
    and an update endpoint (`VEESTADESK_UPDATE_*`).
17. Linux packages need glibc ≥ 2.38 (built on Ubuntu 24.04).
18. Against the open-source server the client logs warnings for failed
    requests to `http://<server>:21114/api/…` (the upstream commercial
    server's API). Upstream behaviour, harmless. Since 2026-12-18 the account
    pages (login, address book, device groups) are hidden unless an API
    server is configured.
19. Hosts under `veesta.com` are treated as the vendor's hosted service, for
    which those API calls are skipped (result of mapping the upstream domain;
    see item 14).
20. The layout is not mirrored for right-to-left languages (upstream).
21. The client screenshots were re-captured on 2026-12-18 with a client
    configured for `127.0.0.1`, not with the built-in server; no log of that
    screenshot run was kept.

## Server

22. Based on 1.1.16; 27 unreleased upstream commits (several hardening) are
    not included. Upstream 1.1.16 writes the private key with the process
    umask; mitigated by `UMask=0077` in the units and a 0750 data directory.
23. **No TCP-only registration.** The open-source server (and Veesta Desk
    Server) does not accept key registration over TCP, so clients that use a
    proxy, "Use WebSocket" or "Disable UDP" cannot register with it.
24. **Change ID relies on machine UUID + last registered IP.** A request is
    accepted when it presents the UUID stored for the old ID and comes from
    the address the device last registered from. Devices behind the same NAT
    address that know each other's UUID are therefore not distinguished. The
    UUID is not public, but it is the only secret in this check.
25. systemd units were never started by systemd (none in the build container).
26. The relay and ID servers treat loopback connections as an admin console
    (upstream): relayed sessions cannot be tested over 127.0.0.1.
27. Docker and Kubernetes files are unmodified upstream files and do not match
    the renamed binaries. Deferred by the owner.
28. The packaged static (musl) server binaries of 2026-12-18 were built from
    the tested source, but the server and integration tests ran on the glibc
    build; the deployment test was last run on 2026-12-17.

## Packaging and licensing

29. RPMs were built but not installed; Flatpak, AppImage and pacman packages
    were not built.
30. No combined third-party licence notice for the Rust crates and native
    libraries is generated yet.
31. Artifacts are unsigned; the bundled OpenSSL embeds its build path.
32. The branding audit including artifacts has not been re-run since the
    round-5 builds (0 unexplained on 2026-12-18, sources and all artifacts including Windows run 5); formerly pending until the
    Windows run-5 artifacts are in.

## Process

33. A product build must not share compiled OpenSSL with an upstream baseline
    build (see `BUILD_REPORT.md`, error 7); `cargo clean -p openssl-sys` when
    switching.
34. Fixtures derived from renamed strings (digests, lengths) are not updated
    by the rebranding tool; the unit tests catch them on Linux only.

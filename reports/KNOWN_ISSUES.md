# Known Issues and Limitations

## Decisions needed from the owner

1. **No server is compiled into the client.** Web pages default to
   `veesta.com`, but an ID server is unusable without its public key, which
   exists only after a Veesta Desk Server is deployed. Until a build sets
   `VEESTADESK_ID_SERVER` and `VEESTADESK_SERVER_PUBLIC_KEY`, users enter the
   server in Settings → Network.
2. **Placeholder artwork.** The "VD" icon and logos are temporary. Replace
   the masters in `branding/` and run `scripts/branding/generate-assets.py`.
3. **Legal identity.** Company name "Veesta" and contact `info@veesta.com`
   were derived from the domain; confirm them. `VEESTADESK_SOURCE_URL` (where
   the corresponding source is offered, required by AGPL-3.0) is not set.
4. **Repository hosting.** Client, server and the `hbb_common` fork exist only
   as bundles in this repository. Hosting needs three sibling repositories
   (the submodule URL is the relative `../hbb_common`).

## Platforms

5. **Windows client: built, not tested on Windows.** The `.exe`, `.msi` and portable zip were produced on a GitHub Actions Windows runner and `veestadesk.exe --version` ran there, but nothing was installed or used: installer, service, shortcuts, URL handler, drivers, remote sessions and coexistence with RustDesk on Windows are untested. Windows SmartScreen will warn because the files are unsigned.
6. Windows shell objects use the identifier form (`VeestaDesk.lnk`,
   Add/Remove Programs "VeestaDesk", service "VeestaDesk Service", printer
   "VeestaDesk Printer"). They are consistent, but not the display form;
   changing them needs a Windows test environment. No code signing.
7. macOS, Android, iOS: not built. The Xcode projects still carry the
   upstream Apple team id; signing, notarisation, provisioning and an Android
   release keystore are needed.
8. Server Windows GUI (`veestadesk-server/ui`): adapted to the renamed
   binaries by inspection, not compiled; `ui/Cargo.lock` has a stale entry.
9. Tests that exist only for Windows or macOS were not run.

## Client

10. Self-update is off. Enabling it needs a release repository, a signing key
    and an update endpoint (`VEESTADESK_UPDATE_*`).
11. Linux packages need glibc ≥ 2.38 (built on Ubuntu 24.04).
12. Against the open-source server the client logs warnings for failed
    requests to `http://<server>:21114/api/…` (the upstream commercial
    server's API). Upstream behaviour, harmless.
13. Hosts under `veesta.com` are treated as the vendor's hosted service, for
    which those API calls are skipped (result of mapping the upstream domain).
14. The layout is not mirrored for right-to-left languages (upstream).
15. The legacy Sciter interface was renamed but not built or tested.

## Server

16. Based on 1.1.16; 27 unreleased upstream commits (several hardening) are
    not included. Upstream 1.1.16 writes the private key with the process
    umask; mitigated by `UMask=0077` in the units and a 0750 data directory.
17. systemd units were never started by systemd (none in the build container).
18. The relay and ID servers treat loopback connections as an admin console
    (upstream): relayed sessions cannot be tested over 127.0.0.1.
19. Docker and Kubernetes files are unmodified upstream files and do not match
    the renamed binaries. Deferred by the owner.

## Packaging and licensing

20. RPMs were built but not installed; Flatpak, AppImage and pacman packages
    were not built.
21. No combined third-party licence notice for the Rust crates and native
    libraries is generated yet.
22. Artifacts are unsigned; the bundled OpenSSL embeds its build path.

## Process

23. A product build must not share compiled OpenSSL with an upstream baseline
    build (see `BUILD_REPORT.md`, error 7); `cargo clean -p openssl-sys` when
    switching.
24. Fixtures derived from renamed strings (digests, lengths) are not updated
    by the rebranding tool; the unit tests catch them on Linux only.

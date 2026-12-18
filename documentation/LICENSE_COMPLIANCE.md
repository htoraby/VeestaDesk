# Licence Compliance

What licences apply to Veesta Desk, what has been preserved, where users see
the derivative-work statement, and what has to be done before each release.
This is engineering documentation, not legal advice; have counsel review the
release process before the first public distribution.

## 1. Licences of the upstream projects

| Project | Licence file | Licence | Upstream copyright strings |
| --- | --- | --- | --- |
| RustDesk client 1.5.5 | `LICENCE` | GNU Affero General Public License v3 (text "Version 3, 19 November 2007") | `Copyright © 2026 Purslane Tech Pte. Ltd. All rights reserved.` (`Cargo.toml` and `libs/portable/Cargo.toml` `LegalCopyright`, `flutter/windows/runner/Runner.rc`, `flutter/macos/Runner/Configs/AppInfo.xcconfig`); upstream About page `Copyright © <year> Purslane Tech Pte. Ltd.` (removed from the Veesta Desk Flutter About page, see §4); crate `authors = ["rustdesk <info@rustdesk.com>"]` |
| RustDesk Server 1.1.16 | `LICENSE` | AGPL-3.0 (same text) | `debian/copyright`: `Copyright 2022 open-trade <info@rustdesk.com>`, `License: AGPL-3.0`; `--help` author `Purslane Ltd. <info@rustdesk.com>` (`src/common.rs`, `src/hbbr.rs`); `authors = ["rustdesk <info@rustdesk.com>"]` |
| hbb_common (both pins) | — (no licence file in the repository) | distributed as part of the two projects above | — |

The client `LICENCE` and the server `LICENSE` are byte-identical
(MD5 `4ae09d45eac4aa08d013b5f2e01c67f6`) and are unchanged in the Veesta Desk
trees. The upstream RPM specs declared `License: GPL-3.0`; the Veesta Desk
working tree now says `AGPL-3.0-only` (the RPM built from it carries that
tag), which is the correct identifier.

Veesta Desk is a modified version of both programs and is therefore
distributed under AGPL-3.0 as a whole.

## 2. Notable third-party components

| Component | How it is included | Licence (as found) |
| --- | --- | --- |
| Rust crates (`Cargo.lock` at 1.5.5: 1026 packages — 954 crates.io, 61 git, 11 path) | statically linked into `libveestadesk` / the server binaries | crates.io packages checked from the local registry: 375 `MIT OR Apache-2.0`, 261 `MIT`, 96 `MIT/Apache-2.0`, 67 `Apache-2.0 OR MIT`, 19 `Apache-2.0`, 15 `BSD-3-Clause`, 7 `ISC`, 4 `BSD-2-Clause`, 4 `BSL-1.0`, plus a few `MPL-2.0` (`epoll`, `option-ext`), `CDLA-Permissive-2.0` (`webpki-roots`), `Unicode-DFS-2016` (`unicode-ident`), `Apache-2.0 AND ISC` (`ring`), and two with a licence file only (`allo-isolate`, `fuchsia-cprng`) |
| `rustdesk-org/*` forks (38 repositories, e.g. `magnum-opus` MIT/Apache-2.0, `rdev` MIT, `parity-tokio-ipc` MIT/Apache-2.0, `rust-sciter` MIT) | git dependencies, unmodified | each fork's own licence |
| Dart/Flutter packages (`flutter/pubspec.lock`) | compiled into the Flutter app | e.g. `get`, `provider`, `window_manager`, `Dash-Chat-2` MIT; `url_launcher` BSD-style (Flutter authors); `rustdesk_desktop_multi_window` Apache-2.0. Flutter writes all package licences into `data/flutter_assets/NOTICES.Z`, which is present in the `.deb` and `.rpm` |
| FFmpeg (vcpkg, static) | linked into the client | the Linux build log reports `License: LGPL version 2.1 or later`; the vcpkg port can enable GPL options, so re-check the line on every build and platform |
| libvpx | vcpkg, static | BSD-3-Clause (WebM Project) |
| aom | vcpkg, static | BSD-2-Clause (Alliance for Open Media) + AOM patent licence |
| opus | vcpkg, static | BSD-3-Clause (Xiph.Org and others) |
| libyuv | vcpkg, static | BSD-3-Clause |
| libjpeg-turbo | vcpkg, static | IJG + BSD-3-Clause (+ zlib for parts) |
| mfx-dispatch | vcpkg, static | MIT-style (Intel) |
| amd-amf, ffnvcodec headers | vcpkg | AMD notice / MIT-style (NVIDIA headers) |
| Sciter | `sciter-rs` bindings (MIT) are compiled into desktop builds; the Sciter engine library (`libsciter-gtk.so`, `sciter.dll`, `libsciter.dylib`) is proprietary, third-party software | not part of the Flutter builds. The **32-bit Windows build** (job `build-windows-x86` in `.github/workflows/build-windows.yml`, legacy Sciter UI) downloads the 32-bit `sciter.dll` from the `c-smile/sciter-sdk` repository at a pinned commit and SHA-256 and puts it into its package, as upstream does. Before distributing that build, check Sciter's own licence terms for redistribution, and have counsel review shipping a proprietary library together with an AGPL-3.0 program (see §8) |
| Windows drivers from `rustdesk-org` (IDD virtual display, printer driver, privacy-mode helper DLL) | fetched by the upstream Windows CI as signed binaries | their own licences; check before shipping a Windows build |
| WiX UI dialogs (`res/msi/Package/UI/*.wxs`), WiX extension strings | MSI build | Microsoft Reciprocal License / Microsoft copyright headers kept |

The licence files of the vcpkg libraries are installed by vcpkg under
`toolchains/vcpkg/installed/<triplet>/share/<port>/copyright`.

## 3. What has been preserved

| Item | Where |
| --- | --- |
| Licence texts | client `LICENCE`, server `LICENSE` (unchanged; excluded from rebranding in `scripts/branding/rebrand.py`); the client `.deb` installs `LICENCE` as `/usr/share/doc/veestadesk/copyright` and `NOTICE.md` next to it, the `.rpm` installs `LICENCE` and `NOTICE.md` to `/usr/share/doc/veestadesk/` (`build.py`, `res/rpm-flutter*.spec`); MSI licence page `res/msi/Package/License.rtf`; server release tarball contains `LICENSE` and `NOTICE.md` |
| Upstream copyright in the product | Windows version resource and Cargo metadata `LegalCopyright = "Based on RustDesk, Copyright © 2026 Purslane Tech Pte. Ltd. Licensed under AGPL-3.0."` (`Cargo.toml`, `libs/portable/Cargo.toml`, `Runner.rc`); macOS `PRODUCT_COPYRIGHT` (same text); legacy Sciter UI About box (`src/ui/index.tis`). The Flutter About page no longer shows it (removed at the owner's request on 2026-12-18, §4). |
| Upstream attribution constants | `hbb_common/src/branding.rs`: `UPSTREAM_NAME`, `UPSTREAM_URL`, `UPSTREAM_SERVER_URL`, `UPSTREAM_COPYRIGHT`, `LICENSE_NAME` |
| `NOTICE.md` | both repositories: derivative statement, upstream copyright, list of modifications, no-affiliation and no-warranty statements; server adds the AGPL §13 network-use notice |
| Authorship metadata | `authors = ["rustdesk <info@rustdesk.com>"]` kept in both `Cargo.toml` (protected in `rules.py`, category 7) |
| Server `--help` | `SERVER_AUTHOR = "Veesta Desk Server, a modified version of RustDesk Server by Purslane Ltd. (AGPL-3.0)"` (`veestadesk-server/src/common.rs`, used by `veestadesk-hbbs` and `veestadesk-hbbr`) |
| Server Debian packaging | `debian/copyright` and the upstream part of `debian/changelog` kept verbatim |
| Upstream documentation | client `docs/` kept verbatim |
| Third-party names | `rustdesk-org/*` forks, driver names and Flutter plugin names unchanged (`rules.py` categories 5 and 6) |

The branding audit (`scripts/test/branding-audit.py`) treats all of these as
retained category-7 references; a rebranding change cannot remove them
without making the audit or the review diff show it.

## 4. Where users see the derivative-work statement

| Place | Text / mechanism |
| --- | --- |
| Client About page, Flutter (desktop `flutter/lib/desktop/pages/desktop_setting_page.dart`, mobile `flutter/lib/mobile/pages/settings_page.dart`) | **No derivative notice any more.** At the owner's request (2026-12-18) the link "Open-source licenses: RustDesk (AGPL-3.0)" and the blue box with the derivative notice and the upstream copyright were removed. The page shows version, build date, fingerprint, privacy and website links, and a "Source code" link **only** when the build sets `VEESTADESK_SOURCE_URL`. Do not re-add the removed items without the owner's agreement. |
| Packages | `LICENCE` and `NOTICE.md` (derivative statement, upstream copyright, modifications) in `/usr/share/doc/veestadesk/` of the `.deb` and `.rpm` |
| Windows installer | MSI licence page `res/msi/Package/License.rtf`, replaced with an AGPL-3.0 notice naming RustDesk and its copyright holders and saying the source is available from the distributor |
| Legacy Sciter UI (32-bit Windows build) | Same as the Flutter About page since 2026-12-18: no derivative notice; a "Source code" link when `VEESTADESK_SOURCE_URL` is set; plus a credit line for the Sciter engine (`showAbout()` in `src/ui/index.tis`). |
| Windows file properties / macOS "Get Info" | `LegalCopyright` / `PRODUCT_COPYRIGHT` "Based on RustDesk, …" |
| Source code | `hbb_common/src/branding.rs` (`UPSTREAM_*` constants and module comment), `NOTICE.md` and README of both repositories |
| READMEs | client and server `README.md` start with the "modified version of RustDesk" statement |
| Server | `--help` author line; Debian package descriptions ("Veesta Desk Server is a modified version of RustDesk Server (AGPL-3.0)") |

**What this means for compliance.** AGPL-3.0 requires that users who receive
the program can obtain its **Corresponding Source** (§6, and §13 for users
who interact with it over a network), and that the **legal notices are
preserved** (§4, §5, §7). With the About notice removed, the running Flutter
client itself no longer tells users that it is AGPL software derived from
RustDesk or where its source is; the licence and attribution remain in
`LICENCE` and `NOTICE.md` shipped in the packages, in the MSI licence text
and in the source. The owner should therefore **set `VEESTADESK_SOURCE_URL`
for every release build**, so that the application itself offers the source
(the "Source code" link appears only then). Whether removing the in-app
notice is acceptable — in particular for "Appropriate Legal Notices" in an
interactive user interface (§0 and §5(d)) — is the owner's decision, to be
reviewed with counsel before distribution. This document does not decide it.

## 5. Obligations when distributing binaries (AGPL-3.0 §§4–6)

Every Veesta Desk binary or package (deb, rpm, MSI, DMG, APK, tarball,
container image) is a conveyance of object code. This includes the
installers handed out by the **self-update tree** on the company server
(`http://vd.veesta.net:21114/updates/`, [SELF_UPDATE.md](SELF_UPDATE.md)):
publishing a release there distributes it to every client that installs it,
so the source offer below applies to those installers too — build them with
`VEESTADESK_SOURCE_URL` set, and keep the source of each published version
available for as long as it is offered. For each one:

1. **Licence text and notices** (§4, §5): include the AGPL-3.0 text and the
   copyright/derivative notices with the program, keep all upstream notices,
   and mark the work as modified with a relevant date (`NOTICE.md`, git
   history).
2. **Corresponding Source** (§6): make the complete source of *that exact
   version* available — the client or server repository at the release
   commit, the matching `hbb_common` fork commit, the build scripts in this
   workspace (`scripts/`), `branding/` and the build-time settings used
   (without secrets). Options:
   - ship the source alongside the binary (§6a/b), or
   - offer it from a network server at no charge, with clear directions next
     to the binary download (§6d). Set `VEESTADESK_SOURCE_URL` at build time
     so the About page links to it; since the About notice was removed this
     link is the only in-app pointer to the source.
   The source exports produced by `scripts/release/export-sources.sh`
   (incremental git bundles in `sources/`) depend on the public upstream
   repositories; for a self-contained offer publish the three repositories
   (or full bundles / tarballs) for the released tags.
3. **Installation information** (§6, "User Products"): if Veesta Desk is ever
   distributed on consumer devices that prevent installing modified
   versions, installation information must be provided.
4. **No additional restrictions** (§10): do not add terms (EULA clauses,
   anti-reverse-engineering terms) that restrict the AGPL rights. The MSI
   licence page was replaced for this reason.

### Current gaps (to close before release)

| Gap | Evidence | Fix |
| --- | --- | --- |
| Client `.deb` / `.rpm` licence text | fixed in the sources: `build.py` and `res/rpm-flutter*.spec` install `LICENCE` and `NOTICE.md` to `/usr/share/doc/veestadesk/` (client commit `834ee22e1`) | verify the package contents on each release |
| MSI says the full licence is "installed with the program (LICENCE)" | `res/msi/Package/License.rtf`; no licence file found in the WiX sources | add `LICENCE` (and `NOTICE.md`) as MSI components, or change the text |
| `VEESTADESK_SOURCE_URL` is not set | `branding.rs` default is empty; since 2026-12-18 the About page has no other licence or attribution text | decide the source location and set it in release builds (§4) |
| In-app notice removed from the Flutter About page | owner's request, 2026-12-18 | owner's decision; review with counsel (§4) |
| 32-bit Windows build bundles the proprietary `sciter.dll` | `.github/workflows/build-windows.yml`, job `build-windows-x86` | check Sciter's redistribution terms and review with counsel before distributing that build |
| No consolidated notice for Rust crates and vcpkg libraries | only Flutter's `NOTICES.Z` is generated | generate a third-party notice file (e.g. with a cargo licence-collection tool over `Cargo.lock`, plus the vcpkg `share/*/copyright` files) and ship it |
| Server release tarball | contains `LICENSE`, `NOTICE.md`, `README.md` | none (verify on each release) |
| Self-update installers carry no separate source offer | the release page `updates/releases/tag/X.Y.Z/index.html` written by `scripts/release/make-update-bundle.sh` lists only the installers and their SHA-256 | set `VEESTADESK_SOURCE_URL` in the builds (About page link); optionally add a source link to the release page |

## 6. Running a modified server for others (AGPL-3.0 §13)

`veestadesk-server` is a modified version of RustDesk Server. If it is run so
that users interact with it over a network (a hosted ID/relay service),
those users must be offered the Corresponding Source of the running
version, at no charge, through a network server. The same holds for the
client if it is ever offered as a network service. Practical steps:

- publish the server repository (and the server `hbb_common` fork branch) at
  the deployed commit, with the build settings used;
- reference it in the service documentation and in `NOTICE.md`; the server
  README and `NOTICE.md` already state the §13 obligation;
- keep deployed binaries traceable to a commit (`veestadesk-utils version`,
  `BUILD-INFO.txt` in the release tarball).

## 7. Trademarks, signatures and identity

- AGPL-3.0 grants no trademark rights. "RustDesk" and its logo are used only
  to identify the upstream project (attribution, links, third-party
  component names). They must not appear as Veesta Desk branding: the brand
  audit enforces this for text, file names, packages and binaries, and the
  upstream artwork has been removed and verified to differ.
- `NOTICE.md` states that Veesta Desk is not affiliated with or endorsed by
  Purslane Tech Pte. Ltd. or the RustDesk project.
- Upstream digital signatures and signing keys are not reused: the
  self-updater no longer trusts the upstream release key and uses its own
  signature context and the Veesta Desk release key (created 2026-12-19,
  secret half held by the owner; [SELF_UPDATE.md](SELF_UPDATE.md#3-the-release-key));
  no upstream code-signing certificate, Apple/Android signing identity or
  server key is present or used. Authenticode code signing of the Windows
  installers is still not configured (company decision).
- The upstream public servers (`rs-ny.rustdesk.com`, `admin.rustdesk.com`,
  `api.rustdesk.com`) are not contacted by default, so the product does not
  use upstream infrastructure under the upstream name.
- Retained names that contain "RustDesk" (signed Windows driver names,
  protocol keys, third-party fork names, "RustDesk Server Pro" in upstream
  text) are technical identifiers or references, not branding
  (`documentation/BRANDING_GUIDE.md` §4).

## 8. Third-party notices

- Keep `NOTICE.md` §"Third-party components" current.
- Ship Flutter's `NOTICES.Z` (automatic) and a generated notice file for Rust
  crates and native libraries (open gap above).
- Re-check the FFmpeg licence line in the vcpkg build log for every platform
  and feature set (hardware codec features differ per platform).
- Do not ship the proprietary Sciter engine with the Flutter builds. The
  32-bit Windows (Sciter UI) build needs it; settle its licence (§2) before
  distributing that build.
- Before shipping Windows builds, confirm the licences of the
  `rustdesk-org` driver binaries fetched by CI.

## 9. Pre-release compliance checklist

- [ ] `LICENCE` / `LICENSE` unchanged; included in every package and installer
- [ ] `NOTICE.md` present, lists the upstream base (tag and commit) and the modifications
- [ ] `VEESTADESK_SOURCE_URL` set, so the About page shows a working "Source code" link (the derivative notice and licence link were removed from the Flutter About page at the owner's request; decision reviewed with counsel)
- [ ] `LICENCE` and `NOTICE.md` present in `/usr/share/doc/veestadesk/` of every Linux package
- [ ] Corresponding Source published for the exact release commits (client, server, both hbb_common fork branches, workspace scripts), also for every version offered through the self-update tree
- [ ] Server operators informed of AGPL §13 (README, NOTICE); hosted service links to its source
- [ ] Package metadata declares `AGPL-3.0` (deb `copyright`, rpm `License`, PKGBUILD `license`, Debian server packages)
- [ ] Third-party notice file generated from `Cargo.lock`, `pubspec.lock` and vcpkg; FFmpeg licence line checked
- [ ] No proprietary Sciter library in any Flutter package; for the 32-bit Sciter build, Sciter's redistribution terms checked
- [ ] `scripts/test/branding-audit.py --artifacts artifacts` passes (no upstream branding, upstream artwork absent)
- [ ] Binaries signed with Veesta keys only; no upstream keys trusted or included
- [ ] No added restrictions in installer texts or terms of service

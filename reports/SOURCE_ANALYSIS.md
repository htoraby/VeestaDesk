# Source Analysis — upstream RustDesk 1.5.5 and RustDesk Server 1.1.16

This report describes the two upstream projects Veesta Desk is derived from,
as they were at the selected release tags, **before** any Veesta Desk change.
All counts were computed from the pristine trees:

```bash
git -C veestadesk        ls-tree -r --name-only 1.5.5     # client
git -C veestadesk-server ls-tree -r --name-only 1.1.16    # server
git -C hbb_common        ls-tree -r --name-only 4aa4ed26519b15ede45ca3fa5b955c687b4cd3ae   # client submodule
git -C hbb_common        ls-tree -r --name-only 83419b6549636ee39dacef7776c473f5802e08d6   # server submodule
```

(the trees were exported with `git archive <tag>` into a scratch directory for
the content counts). A pristine client checkout used for the baseline build
is kept at `toolchains/baseline/rustdesk` (HEAD = tag 1.5.5).

## 1. Acquisition record

| Component | Repository | Tag | Commit | Tag commit date |
| --- | --- | --- | --- | --- |
| Client | https://github.com/rustdesk/rustdesk | `1.5.5` (lightweight) | `c8fcee54fa301850cbe22190e0c2dc38ba4f67bf` | 2026-12-08 19:34 +0800 ("rustdesk 1.5.5") |
| Server | https://github.com/rustdesk/rustdesk-server | `1.1.16` (lightweight) | `73523b31cfd25d77dee862e6fc9f5e1fb5e485ef` | 2026-07-21 05:26 +0800 ("bump version") |
| hbb_common, pinned by client 1.5.5 | https://github.com/rustdesk/hbb_common | — | `4aa4ed26519b15ede45ca3fa5b955c687b4cd3ae` | 2026-11-27 22:37 +0800 (merge of PR #650) |
| hbb_common, pinned by server 1.1.16 | https://github.com/rustdesk/hbb_common | — | `83419b6549636ee39dacef7776c473f5802e08d6` | 2025-03-06 09:20 +0800 (merge of PR #53) |

- Acquisition date: 2026-12-17T21:36Z (`reports/PROJECT_STATUS.md`).
- Each repository was cloned with full history and the remote name
  `upstream`; the Veesta Desk work lives on branch `veestadesk` (client,
  server) and on branches `veestadesk-client` / `veestadesk-server`
  (hbb_common fork). The pins are recorded in `scripts/env.sh`.
- Upstream `.gitmodules` (both projects): one submodule,
  `libs/hbb_common` → `https://github.com/rustdesk/hbb_common`.
- The client submodule commit `4aa4ed2…` was also the head of
  `hbb_common` `upstream/main` when fetched
  (`git rev-list --count 4aa4ed2..upstream/main` = 0).

### Build tool versions (pinned in `scripts/env.sh`, taken from upstream CI)

| Tool | Version | Upstream source of the pin |
| --- | --- | --- |
| Rust (client) | 1.75.0 | `.github/workflows/flutter-build.yml`: `RUST_VERSION: "1.75"` (`MAC_RUST_VERSION` is 1.81, not used here) |
| Rust (server) | 1.90.0 | `rustdesk-server/.github/workflows/build.yaml`: `toolchain: "1.90"` |
| Flutter (application) | 3.24.5 (+ upstream `dropdown_menu` SDK patch) | `flutter-build.yml`: `FLUTTER_VERSION: "3.24.5"` |
| Flutter (bridge generation) | 3.22.3 | `bridge.yml`: `flutter-version: "3.22.3"` |
| flutter_rust_bridge_codegen | 1.80.1 | `bridge.yml` |
| cargo-expand | 1.0.95 | `bridge.yml` |
| vcpkg | commit `9e593bb18ea69cc5095e012465dcd675a822ed0d` (2026.07.29) | `flutter-build.yml`: `VCPKG_COMMIT_ID` |
| CMake (for vcpkg) | 4.3.0 | vcpkg 2026.07.29 SPDX scripts need CMake ≥ 4.3 |
| Host | Ubuntu 24.04 x86-64, GCC 13.3, Clang 18.1 | build machine |

## 2. Version compatibility

- **Client 1.5.5** and **server 1.1.16** were the newest release tags of their
  repositories at acquisition time (`git tag --sort=-creatordate`: client
  `1.5.5, 1.5.4, 1.5.3, …` besides the moving `nightly` tag; server
  `1.1.16, 1.1.15, …`).
- The OSS server and the client share the rendezvous/relay protocol through
  `hbb_common`. The protocol files differ in revision (the server pins a much
  older `hbb_common`, 2025-03-06, than the client, 2026-11-27), but the
  upstream project releases them as a compatible pair: the newest client
  release is expected to work against the newest OSS server release. This was
  confirmed here by the integration test (`scripts/test/integration-test.sh`,
  23/23 checks: registration, direct and relayed sessions, wrong password,
  wrong server key, no-server behaviour).
- Upstream `rustdesk-server` `master` has **27 commits after 1.1.16** that are
  in no release (newest 2026-12-05). They change 19 files (+4311/−608 lines),
  bump the server's `hbb_common` pin from `83419b6` to `69cea8d`
  (2026-07-26; an ancestor of the client's `4aa4ed2`, 152 commits behind it)
  and include several security-hardening fixes. They were **not** taken,
  because only released code was to be used:

```text
$ git -C veestadesk-server log --oneline 1.1.16..upstream/master
691a45e Update rustls to 0.23.48 and replace the reqwest fork for security advisories (#761)
a04cdde Strip controller-supplied permissions from OSS relay requests (#756)
680b603 fix(hbbr): match IPv4 clients against the relay lists in their IPv4 form (#748)
0415b0e Bound message sizes on hbbs and hbbr (#747)
98ffcee Bound console reply writes with a deadline (#746)
36a0996 fix: write complete administrative console responses (#717)
1bd3938 Bound stalled relay writes in both directions (#723)
e5c0a42 Preserve connection ports when applying forwarded WebSocket IPs (#725)
474fbc7 Bound WebSocket upgrade handshake duration (#722)
134008e Fix relay waiter expiration after pair ID reuse (#721)
08cd442 Cover more relay UUID spellings in the validation test
44de977 Validate relay UUIDs before forwarding
2215e70 (repository housekeeping: removes a top-level file)
873230e fix: key file perm (#705)
5e37f45 Fix/punch reqs bound (#713)
a7736be Delete .github/dependabot.yml
6e7de5b Git submodule: Bump libs/hbb_common from `5438d20` to `69cea8d` (#687)
af7d7f0 fix bin
538aef7 bind interface and refactor doc
5530085 fix review
09b9539 configure doc
30fba48 bump version
0d915e6 Update protobuf to 3.7.2 (#684)
109d9a2 fix more UDP reflection/amplification
70dcfde https://github.com/rustdesk/rustdesk-server/issues/634
ea72cf2 Git submodule: Bump libs/hbb_common from `83419b6` to `5438d20` (#682)
60645b0 Update build.yaml
```

  The client repository's `upstream/master` was 55 commits past 1.5.5 at the
  last fetch; those are also unreleased and not included.

## 3. Inventory

### 3.1 File counts by type

Counts are tracked files at the tag, excluding the submodule (listed
separately).

| Type | Client 1.5.5 | Server 1.1.16 | hbb_common `4aa4ed2` | hbb_common `83419b6` |
| --- | ---: | ---: | ---: | ---: |
| **All tracked files** | **1135** | **109** | **33** | **25** |
| Rust (`.rs`) | 349 | 24 | 28 | 21 |
| Dart (`.dart`) | 181 | — | — | — |
| C / C++ (`.c .cc .cpp .h .hpp`) | 43 | — | — | — |
| Objective-C (`.m .mm`) | 1 | — | — | — |
| Swift | 4 | — | — | — |
| Kotlin | 18 | — | — | — |
| Python | 20 | — | — | — |
| Shell (`.sh`) | 19 | 2 (+ `rcd/*`, Debian maintainer scripts without extension) | — | — |
| Protocol Buffers (`.proto`) | 1 (`libs/base/protos/message.proto`) | — | 1 (`protos/rendezvous.proto`) | 2 (`message.proto`, `rendezvous.proto`) |
| GitHub Actions workflows | 12 | 1 (`build.yaml`) | — | — |
| Other YAML | 11 | 4 | — | — |
| TOML | 12 | 4 | 1 | 1 |
| WiX (`.wxs .wxi .wxl`) | 14 (+ `.wixproj`, `.sln`, `.rtf`) | — | — | — |
| CMake (`CMakeLists.txt`, `.cmake`) | 17 | — | — | — |
| Sciter TIS / CSS / HTML (legacy UI) | 12 / 6 / 5 | — / 1 / 1 (Tauri GUI) | — | — |
| Xcode (`.xcconfig .pbxproj .plist .storyboard .xib .entitlements …`) | 8 / 2 / 11 / 2 / 1 / 3 | — | — | — |
| Gradle | 3 | — | — | — |
| RPM specs | 4 | — | — | — |
| Patches (`.patch`, `.diff`) | 46 (vcpkg overlays, AppImage, Flutter) | — | — | — |
| Markdown | 84 (66 under `docs/`) | 3 | — | — |
| PNG / SVG / ICO / ICNS | 61 / 59 / 3 / 1 | 14 / — / 1 / 1 | — | — |
| NSIS / Windows `.exe` | — | 1 / 1 (`ui/setup/service/nssm.exe`) | — | — |

### 3.2 Layout of the client (`rustdesk` 1.5.5)

| Path | Content |
| --- | --- |
| `src/` | Rust core: connection client/server, platform integration (`src/platform/`), IPC, the self-updater, the legacy Sciter UI (`src/ui/`), translations (`src/lang/`), Flutter FFI (`src/flutter_ffi.rs`, `src/flutter.rs`) |
| `libs/` | workspace crates `base` (protobuf `message.proto`, file transfer, platform helpers), `scrap` (capture/codecs), `enigo` (input), `clipboard`, `virtual_display`, `remote_printer`, `portable` (Windows portable packer), `libxdo-sys-stub`, and the submodule `hbb_common` |
| `flutter/` | Flutter application (`lib/`, platform runners `linux/ windows/ macos/ android/ ios/`, `web/`, `test/`) |
| `res/` | packaging (`DEBIAN/`, `rpm*.spec`, `PKGBUILD`, `msi/`, `fdroid/`, `osx-dist.sh`), service unit, desktop files, artwork, vcpkg overlay ports (`res/vcpkg/`: aom, ffmpeg, libvpx, libyuv, mfx-dispatch, opus), update metadata tools (`res/update/`), server-console helper scripts |
| `flatpak/`, `appimage/`, `fastlane/` | Flatpak manifest and AppStream metadata, AppImageBuilder recipes, Android store metadata (7 locales) |
| `.github/workflows/` | 12 workflows: `bridge.yml`, `ci.yml`, `clear-cache.yml`, `fdroid.yml`, `flutter-build.yml`, `flutter-ci.yml`, `flutter-nightly.yml`, `flutter-tag.yml`, `playground.yml`, `pr-evidence-check.yml`, `third-party-RustDeskTempTopMostWindow.yml`, `update-webpki-roots.yml` |
| `build.py`, `build.rs`, `Cargo.toml`, `vcpkg.json` | top-level build entry points |
| `Dockerfile`, `entrypoint.sh` | build container (Debian trixie) used to compile the Linux client |
| `docs/` | 66 Markdown files: translated READMEs, CONTRIBUTING, CODE_OF_CONDUCT, SECURITY |

### 3.3 Layout of the server (`rustdesk-server` 1.1.16)

| Path | Content |
| --- | --- |
| `src/` | `main.rs` (hbbs), `hbbr.rs` (hbbr), `utils.rs` (rustdesk-utils), `rendezvous_server.rs`, `relay_server.rs`, `peer.rs`, `database.rs` (SQLite via sqlx; sample `db_v2.sqlite3` is tracked), `common.rs` |
| `debian/` | Debian packaging: `control.tpl`, `rules`, three binary packages `rustdesk-server-hbbs`, `-hbbr`, `-utils` with maintainer scripts, `copyright`, `changelog` |
| `systemd/` | `rustdesk-hbbs.service`, `rustdesk-hbbr.service` |
| `rcd/` | FreeBSD rc.d scripts `rustdesk-hbbs`, `rustdesk-hbbr` |
| `docker/`, `docker-classic/`, `docker-compose.yml`, `kubernetes/example.yaml` | container images (s6-overlay and classic) and an example deployment; CI publishes `ghcr.io/rustdesk/rustdesk-server(-s6)` |
| `ui/` | Windows server GUI (Tauri): `tauri.conf.json`, `setup.nsi`, NSSM service wrapper, 16 icons |
| `.github/workflows/build.yaml` | release build (Linux, Windows, Docker) |

### 3.4 Cargo, Flutter and lock files

| Project | Manifests | Lock files |
| --- | --- | --- |
| Client | `Cargo.toml`, `libs/{base,clipboard,enigo,libxdo-sys-stub,portable,remote_printer,scrap,virtual_display,virtual_display/dylib}/Cargo.toml`, `libs/hbb_common/Cargo.toml` | `Cargo.lock` (1026 packages: 954 crates.io, 61 git, 11 path), `libs/portable/Cargo.lock`, `libs/virtual_display/Cargo.lock` |
| Client (Flutter) | `flutter/pubspec.yaml` (`name: flutter_hbb`, `version: 1.5.5+73`) | `flutter/pubspec.lock` |
| Server | `Cargo.toml` (package `hbbs` 1.1.16; bins `hbbr`, `rustdesk-utils`), `ui/Cargo.toml`, `ui/html/package.json` | `Cargo.lock`, `ui/Cargo.lock` |

Upstream crate identity: package `rustdesk`, library `librustdesk`
(`crate-type = ["cdylib", "staticlib", "rlib"]`), extra binaries `naming` and
`service`, `authors = ["rustdesk <info@rustdesk.com>"]`.

### 3.5 Rust ↔ Flutter bridge

- flutter_rust_bridge **1.80.1** (`Cargo.toml`: `flutter_rust_bridge = "=1.80"`
  behind feature `flutter`; `flutter/pubspec.yaml`: `flutter_rust_bridge: "1.80.1"`).
- Input: `src/flutter_ffi.rs` (317 `pub fn` items). Generated, git-ignored
  outputs: `src/bridge_generated.rs`, `src/bridge_generated.io.rs`,
  `flutter/lib/generated_bridge.dart`, `flutter/lib/generated_bridge.freezed.dart`,
  `flutter/{macos,ios}/Runner/bridge_generated.h`. Upstream regenerates them in
  `bridge.yml`; here `scripts/build/generate-bridge.sh` does the same.
- Generated Dart class: `RustdeskImpl` (`flutter/lib/models/native_model.dart`).
- Native entry points: `rustdesk_core_main` (`src/flutter.rs:114`, called by
  `flutter/linux/main.cc` through `dlsym` and by
  `flutter/macos/Runner/MainFlutterWindow.swift`), `rustdesk_core_main_args`
  (Windows, `flutter/windows/runner/main.cpp` via `GetProcAddress`).
- Library names loaded at run time: `librustdesk.so` (Linux, Android),
  `librustdesk.dll` (Windows) in `native_model.dart`; macOS uses the
  executable itself (`liblibrustdesk.dylib` is embedded by the Xcode project),
  iOS links the static `liblibrustdesk.a`. Linux CMake renames
  `liblibrustdesk.so` to `lib/librustdesk.so` in the bundle.

### 3.6 Protocol, ports and service endpoints

| Item | Upstream location | Value at the tag |
| --- | --- | --- |
| Peer protocol | `libs/base/protos/message.proto` (client 1.5.5; moved out of hbb_common) | — |
| Rendezvous protocol | `libs/hbb_common/protos/rendezvous.proto` | — |
| Server copy of both | `libs/hbb_common/protos/{message,rendezvous}.proto` at `83419b6` | — |
| Ports | `hbb_common/src/config.rs` `RENDEZVOUS_PORT`=21116, `RELAY_PORT`=21117, `WS_RENDEZVOUS_PORT`=21118, `WS_RELAY_PORT`=21119; server `src/utils.rs` doctor: 21114 API, 21115 NAT test | unchanged by Veesta Desk |
| Public ID server | `hbb_common/src/config.rs:116` `RENDEZVOUS_SERVERS = &["rs-ny.rustdesk.com"]` | upstream public service |
| Server key | `hbb_common/src/config.rs:117` `RS_PUB_KEY` | the upstream public server's Ed25519 key (base64) |
| Application name / organisation | `hbb_common/src/config.rs:71` `APP_NAME = "RustDesk"`; `:57` `ORG = "com.carriez"` | one string used both for paths and for display |
| Version check | `hbb_common/src/lib.rs:511` `https://api.rustdesk.com/version/latest`, types `rustdesk-client` / `rustdesk-server`; called daily by the server (`src/common.rs` `check_software_update`) | sends OS, version, arch and a device fingerprint |
| API server default | client `src/common.rs:1320` `https://admin.rustdesk.com` (fallback when no server configured) | |
| `is_public()` | client `src/common.rs:1324` — true for `rustdesk.com` and `*.rustdesk.com` hosts | |
| Self-update | `src/updater.rs`, `src/updater/{artifact,download}.rs`, `src/update_metadata.rs`, `src/update_metadata/{artifact,offline}.rs`, `src/update_hash.rs`, `src/manual_update.rs`, `res/update/*.py` | trusted Ed25519 key `key_id "2026-ed25519-main"` compiled in; signature context `"RustDesk update metadata v1\n"`; artifacts accepted only from `https://github.com/rustdesk/rustdesk/releases/download/<tag>/` |

### 3.7 Submodules and third-party forks

- One submodule per project: `libs/hbb_common`.
- **38 distinct `github.com/rustdesk-org/*` repositories** are pulled as git
  dependencies by the client's Cargo manifests (27 dependency lines:
  21 in `Cargo.toml`, 3 in `libs/scrap`, 2 in `libs/enigo`, 1 in
  `libs/clipboard`), by `libs/hbb_common/Cargo.toml` (9 lines) and by
  `flutter/pubspec.yaml` (8 packages). Examples: `magnum-opus`, `hwcodec`,
  `rdev`, `cpal` (branch `osx-screencapturekit`), `rust-sciter` (branch `dyn`),
  `netdev` (branch `rustdesk-0.22`), `kcp-sys` (branch `rustdesk-patches`),
  `wezterm` (branch `rustdesk/pty_based_0.8.1`), `webrtc`, `tungstenite-rs`,
  `confy`, `sysinfo`, Flutter `window_manager`, `rustdesk_desktop_multi_window`,
  `Dash-Chat-2`, `uni_links`.
- Server: `rustdesk-org/reqwest` (two target-specific lines),
  `open-trade/async-speed-limit`, and through its hbb_common `confy`,
  `tokio-socks`, `sysinfo`, `default_net`, `machine-uid`.
- Other git dependencies: `tauri-apps/tray-icon`, `clslaid/x11-clipboard`,
  `clslaid/cacao`, `21pages/flutter-desktop-embedding`.
- Windows components fetched by CI from `rustdesk-org`: the IDD virtual
  display driver (`RustDeskIddDriver`), the printer driver
  (`RustDeskPrinterDriver`) and the privacy-mode helper
  (`RustDeskTempTopMostWindow`, built by its own workflow).

### 3.8 Build, installation and packaging

| Area | Files |
| --- | --- |
| Build driver | `build.py` (Flutter/legacy, deb, AppImage/Flatpak helpers, macOS bundle, Windows portable) |
| Debian | `res/DEBIAN/{preinst,postinst,prerm,postrm}`; control file generated in `build.py` |
| RPM | `res/rpm.spec`, `rpm-suse.spec`, `rpm-flutter.spec`, `rpm-flutter-suse.spec` |
| Arch | `res/PKGBUILD`, `res/pacman_install` |
| Flatpak | `flatpak/rustdesk.json` (id `com.rustdesk.RustDesk`), `flatpak/com.rustdesk.RustDesk.metainfo.xml` |
| AppImage | `appimage/AppImageBuilder-{x86_64,aarch64}.yml`, `build-apprun.sh`, two patches |
| Windows MSI | `res/msi/` (WiX: `Package/Package.wxs`, `Components/{RustDesk,Folders,Regs}.wxs`, `CustomActions/` C++ DLL, `preprocess.py`, `License.rtf`) |
| macOS | `res/osx-dist.sh`, `src/platform/privileges_scripts/{agent,daemon}.plist`, `install/uninstall/update.scpt` |
| Android | `flutter/android/` (Gradle), `res/fdroid/`, `fastlane/metadata/android/` |
| Server | `debian/`, `systemd/`, `rcd/`, `docker*/`, `kubernetes/`, `ui/setup.nsi` |

OS service definitions: client `res/rustdesk.service` (systemd, `ExecStart=/usr/bin/rustdesk --service`),
macOS launchd plists (`com.carriez.RustDesk_service`, `com.carriez.RustDesk_server`),
Windows service created by code (`src/platform/windows.rs`,
`flutter/windows/runner/service_control.h`) and by the MSI custom actions,
Android `MainService.kt`. Server: `systemd/rustdesk-hbbs.service` /
`rustdesk-hbbr.service` (WorkingDirectory `/var/lib/rustdesk-server/`, logs
in `/var/log/rustdesk-server/`), FreeBSD `rcd/*`, Windows via NSSM.

### 3.9 Resources, artwork and translations

- Artwork: client 61 PNG, 59 SVG, 3 ICO, 1 ICNS (application icons in
  `res/`, Flutter runner icons, Android mipmaps, iOS app icon set,
  `res/rustdesk-banner.svg`, `res/rustdesk-server-pro-ar.svg`, store images);
  server 14 PNG + ICO + ICNS for the Tauri GUI.
- Translations: `src/lang/*.rs`, **53 language files** (plus `template.rs`
  and `README.md`), **833 keys** in `template.rs`. Ten keys contain the brand
  and therefore are themselves lookup identifiers:
  `About RustDesk`, `Keep RustDesk background service`, `Show RustDesk`,
  `RustDesk storage`, `RustDesk cannot reach the desktop session …`,
  `RustDesk could not load a GStreamer component … ({})`,
  `RustDesk could not obtain a usable screen from the XDG Desktop Portal …`,
  `verify_rustdesk_password_tip`, `upgrade_remote_rustdesk_client_to_{}_tip`,
  `upgrade_rustdesk_server_pro_to_{}_tip`.
  Translations attach grammatical endings to the name (German
  `RustDesk-Passwort`, Estonian `RustDeski`, `RustDeskile`).

### 3.10 Application identifiers upstream

| Identifier | Where |
| --- | --- |
| `com.carriez.flutter_hbb` | Android `namespace`/`applicationId`, Linux GTK `APPLICATION_ID` (47 occurrences) |
| `com.carriez.flutterHbb` | macOS / iOS `PRODUCT_BUNDLE_IDENTIFIER` |
| `com.carriez.rustdesk`, `com.carriez.RustDesk_service`, `com.carriez.RustDesk_server` | macOS launchd labels, Info.plist, Cargo bundle metadata |
| `org.rustdesk.rustdesk` | D-Bus name and Flutter method-channel prefix (11 occurrences) |
| `com.rustdesk.RustDesk` | Flatpak application id |
| `rustdesk://` | URL scheme (`CFBundleURLSchemes`, `x-scheme-handler/rustdesk` in `res/rustdesk-link.desktop`, Windows `URL Protocol` registration in `src/platform/windows.rs`) |
| `carriez` overall | 102 occurrences in 64 files |

## 4. Hardcoded brand references

Regular expression `rust[ _-]?desk`, case-insensitive, over the text of every
tracked file (binary files such as images contain none):

| Tree | Occurrences | Files | File/directory names containing the brand |
| --- | ---: | ---: | ---: |
| Client 1.5.5 | **6662** | **405** | 10 |
| hbb_common `4aa4ed2` (client) | 78 | 11 | 0 |
| Server 1.1.16 | **302** | **40** | 13 |
| hbb_common `83419b6` (server) | 29 | 7 | 0 |

### 4.1 Client by area

| Area | Occurrences | Files | Note |
| --- | ---: | ---: | --- |
| `src/` | 2851 | 140 | of which `src/lang/` 2122 in 54 files, `src/platform/` 245, `src/server/` 103, `src/updater/` 39 |
| `docs/` | 1936 | 66 | translated upstream READMEs/guides |
| `flutter/` | 449 | 88 | `flutter/lib` 214 in 44 files |
| `.github/` | 447 | 13 | `flutter-build.yml` alone 349 |
| `res/` | 380 | 33 | packaging, MSI (60), update tools |
| root files | 333 | 10 | `build.py` 153, `README.md` 75, `Cargo.lock` 57, `Cargo.toml` 37 |
| `libs/` | 136 | 41 | |
| `fastlane/` | 63 | 7 | |
| `flatpak/` | 35 | 2 | |
| `appimage/` | 29 | 3 | |
| `.cargo/`, `examples/` | 3 | 2 | |

Server by area: `rcd/` 100, `debian/` 81, root files 48, `.github/` 21,
`ui/` 15, `kubernetes/` 15, `src/` 13, `systemd/` 8, `docker/` 1.

### 4.2 By spelling

| Spelling | Client | hbb_common (client) | Server | hbb_common (server) |
| --- | ---: | ---: | ---: | ---: |
| `rustdesk` | 3765 | 68 | 275 | 24 |
| `RustDesk` | 2693 | 8 | 22 | 2 |
| `RUSTDESK` | 128 | 2 | 1 | 3 |
| `rustDesk` | 46 | — | — | — |
| `Rustdesk` | 27 | — | 4 | — |
| `Rust Desk`, `rust desk`, `Rust_Desk` | 1 each | — | — | — |

Paths containing the brand — client: `res/rustdesk.desktop`,
`res/rustdesk-link.desktop`, `res/rustdesk.service`, `res/rustdesk-banner.svg`,
`res/rustdesk-server-pro-ar.svg`, `res/msi/Package/Components/RustDesk.wxs`,
`flatpak/rustdesk.json`, `flatpak/com.rustdesk.RustDesk.metainfo.xml`,
`flutter/lib/models/rustdesk_terminal.dart`,
`.github/workflows/third-party-RustDeskTempTopMostWindow.yml`; server: nine
`debian/rustdesk-server-*` files, `systemd/rustdesk-hbb{s,r}.service`,
`rcd/rustdesk-hbb{s,r}`. In addition the Android sources live under
`flutter/android/app/src/main/kotlin/com/carriez/flutter_hbb/`.

## 5. What must change and what must not

`scripts/branding/rules.py` classifies every reference into seven categories.

### 5.1 Areas that must change for a complete rebrand

| Category | Examples in the upstream trees |
| --- | --- |
| 1 User-facing branding | window titles, About page, tray, notifications, installer text, translations (`src/lang/*.rs`), `.desktop` files, AppStream metadata, store text (`fastlane/`), artwork, README |
| 2 Internal product identifiers | `APP_NAME`/`ORG` in hbb_common, config/log/IPC paths derived from them, crate/library names (`rustdesk`, `librustdesk`), FFI entry points (`rustdesk_core_main`), `RustdeskImpl`, environment variables `RUSTDESK_*`, application ids (`com.carriez.*`, `org.rustdesk.rustdesk`), URL scheme, service/registry names, MSI component GUIDs and upgrade code |
| 3 Build / packaging identifiers | package names (deb/rpm/pacman/Flatpak/AppImage), install paths, systemd units, server binaries `hbbs`/`hbbr`/`rustdesk-utils`, Debian package names, CI artifact names |
| — Service endpoints (not a text rename) | `RENDEZVOUS_SERVERS`, `RS_PUB_KEY`, `admin.rustdesk.com`, `api.rustdesk.com/version/latest`, the update key and release URL: these must be **removed**, not renamed, because a different host without its own key and release infrastructure is not a working service |

### 5.2 Areas that must NOT change

| Category | Examples | Why |
| --- | --- | --- |
| 4 Protocol / compatibility | `"rustdesk_virtual_displays"` platform-addition key (`src/virtual_display_manager.rs:56`, `flutter/lib/consts.dart:26`); Android path marker `/@rustdesk/` (`DocumentStorage.kt`, `flutter/lib/utils/android_documents.dart`); help-link keys `"rustdesk docs home"` etc. (`hbb_common/src/config.rs:104`); protobuf definitions; ports | exchanged between peers; changing them breaks interoperability with other clients |
| 5 Third-party dependencies | `rustdesk-org/*` git URLs and their branch names (`rustdesk-0.22`, `rustdesk-patches`, `rustdesk/pty_based_0.8.1`); `rustdesk_desktop_multi_window`; signed Windows drivers `RustDeskIddDriver`, `RustDeskPrinterDriver`; privacy window class `RustDeskPrivacyWindowClass` | the names exist in other repositories or in signed binaries Veesta Desk does not rebuild |
| 6 Upstream references | `github.com/rustdesk/*` issue/PR links in comments, `ghcr.io/rustdesk/*`, the commercial product name "RustDesk Server Pro" (and the key `upgrade_rustdesk_server_pro_to_{}_tip`), upstream `docs/` | they point at the real upstream project and must stay accurate |
| 7 Copyright / licensing | `LICENCE`/`LICENSE`, "Purslane Tech Pte. Ltd." copyright in `Cargo.toml` `LegalCopyright`, `Runner.rc`, `AppInfo.xcconfig`, About page; `authors = ["rustdesk <info@rustdesk.com>"]`; server `debian/copyright`, `.author("Purslane Ltd. …")` | AGPL-3.0 requires keeping the notices |

### 5.3 Why a global search-and-replace is wrong

1. **Git dependencies break.** `default-net = { git = "…/rustdesk-org/netdev", branch = "rustdesk-0.22" }`
   and `kcp-sys … branch = "rustdesk-patches"` (`Cargo.toml:76,90`) — renamed
   URLs or branch names do not exist; `cargo` cannot resolve the lock file.
2. **Signed drivers and helper DLLs.** `RustDeskIddDriver` (driver, device and
   INF names in `libs/virtual_display/dylib/src/win10/IddController.c`) and
   `RustDeskPrinterDriver` are fixed by binaries signed upstream; a renamed
   string no longer matches the installed driver.
3. **Wire identifiers.** `"rustdesk_virtual_displays"` and `/@rustdesk/tree/`
   are sent to the peer; renaming them makes a Veesta Desk client
   incompatible with every other client.
4. **One name, two meanings.** Upstream `APP_NAME = "RustDesk"` is both the
   path/IPC/registry identifier and the displayed name. Replacing it with
   "Veesta Desk" puts a space into paths, service and pipe names; replacing
   it with "VeestaDesk" puts an identifier into titles and prose. The name
   had to be split into `APP_NAME` and `APP_DISPLAY_NAME`.
5. **Translation keys are identifiers.** `("About RustDesk", …)` is looked up
   by its key; key and call sites must be renamed together, and the
   translations attach suffixes (`RustDeski`, `RustDesk-Passwort`) that a
   word-boundary regex would miss or mangle.
6. **Hosts are not interchangeable.** `rs-ny.rustdesk.com` +
   `RS_PUB_KEY`, `admin.rustdesk.com` and the update key would become
   addresses of servers that do not exist (or that are not under Veesta's
   control) — they must be removed instead.
7. **Attribution must stay.** "Copyright © 2026 Purslane Tech Pte. Ltd.",
   `authors` metadata and the licence texts are legal notices.
8. **Non-textual identity.** The MSI component GUIDs in `res/msi/Package/**/*.wxs`
   contain no brand text but would make Windows treat both products as the
   same components; they need their own deterministic remapping
   (`scripts/branding/msi-guid-map.json`, 21 GUIDs).

## 6. Baseline build results (unmodified upstream)

From `reports/PROJECT_STATUS.md` section 5, built with the toolchain in
section 1:

| Build | Result |
| --- | --- |
| Server 1.1.16 | **OK** — `hbbs`, `hbbr`, `rustdesk-utils` (about 6 min); binaries kept in `toolchains/baseline/server/` (9,554,776 / 3,268,952 / 471,792 bytes) |
| Client 1.5.5 (Linux, Flutter) | **OK** — `rustdesk-1.5.5.deb`, 28,069,254 bytes (cargo about 14 min + Flutter build) |

Other platforms (Windows, macOS, Android, iOS) were not built: this
environment is Linux only.

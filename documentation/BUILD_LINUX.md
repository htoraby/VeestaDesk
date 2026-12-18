# Building the Linux client

This describes the reproducible build of the Veesta Desk client for Linux
x86-64 on Ubuntu 24.04, using the scripts in the workspace. The result is
`veestadesk-<version>.deb` (product version 1.5.6 at the time of writing,
set with `scripts/release/set-version.sh`; the code is based on upstream
1.5.5). Everything below was run in this workspace; the
timings are the ones observed here.

The build follows the upstream `build-rustdesk-linux` CI job (Flutter
desktop app on a Rust core library). All versions are pinned in
`scripts/env.sh` and come from the upstream CI definitions of the selected
release.

## Pinned versions

| Item | Version | Variable in `scripts/env.sh` |
| --- | --- | --- |
| Client source | upstream tag `1.5.5` (`c8fcee54fa301850cbe22190e0c2dc38ba4f67bf`) + branch `veestadesk` | `UPSTREAM_CLIENT_TAG`, `UPSTREAM_CLIENT_SHA` |
| Rust (client) | 1.75.0 | `CLIENT_RUST_VERSION` |
| Flutter (application build) | 3.24.5, with upstream's `dropdown_menu` SDK patch | `FLUTTER_VERSION`, `FLUTTER_SHA256` |
| Flutter (bridge generation only) | 3.22.3 | `FLUTTER_BRIDGE_VERSION` |
| flutter_rust_bridge_codegen | 1.80.1 | `FLUTTER_RUST_BRIDGE_VERSION` |
| cargo-expand | 1.0.95 | `CARGO_EXPAND_VERSION` |
| vcpkg | commit `9e593bb18ea69cc5095e012465dcd675a822ed0d` (2026.07.29), triplet `x64-linux` | `VCPKG_COMMIT_ID`, `VCPKG_TRIPLET` |
| CMake for vcpkg | 4.3.0 (private copy) | `VCPKG_CMAKE_VERSION` |
| Compilers (system) | GCC 13.3, Clang 18.1 | — |

The client deliberately stays on upstream's pinned Rust 1.75.0; the server
uses 1.90.0. Do not build the client with a newer default toolchain.

## Prerequisites

- Ubuntu 24.04 x86-64 (the scripts also name Debian 12+, but only Ubuntu
  24.04 was used).
- `sudo` (or root), network access to the Ubuntu archive, `sh.rustup.rs`,
  `storage.googleapis.com` (Flutter), GitHub (git clones) and the package
  registries used by cargo and pub.
- Disk space for `toolchains/` (two Flutter SDKs, vcpkg with its built
  libraries and binary cache, the shared cargo target directory).
- The three source repositories next to the workspace (see below).

## Step by step

All commands are run from the workspace root.

### 1. System packages

```bash
scripts/setup/install-system-deps.sh
```

Installs with `apt-get` the build packages from the upstream Linux CI job
(build-essential, clang, cmake, GTK 3, GStreamer, PulseAudio, ALSA, libva,
libxdo, xcb, PAM, nasm/yasm, ninja, meson, libdrm/EGL/GLES, `rpm`, …) plus the
runtime and test tools used by the test scripts (Xvfb, xdotool, ImageMagick,
dbus-x11, Mesa software GL, sqlite3, netcat, iproute2). It uses `sudo` when
not run as root.

### 2. Rust toolchains and bridge tools

```bash
scripts/setup/install-rust.sh
```

Installs `rustup` if missing, then toolchains 1.75.0 (client) and 1.90.0
(server) with the `minimal` profile plus `rustfmt`. With the client
toolchain it then installs `cargo-expand` 1.0.95 and
`flutter_rust_bridge_codegen` 1.80.1 (feature `uuid`), exactly as upstream's
`bridge.yml`. Set `SKIP_BRIDGE_TOOLS=1` to skip the two tools (only possible
if you never regenerate the bridge).

### 3. Flutter SDKs

```bash
scripts/setup/install-flutter.sh
```

Downloads Flutter 3.24.5 into `toolchains/flutter-3.24.5` (verifying the
SHA-256 from `env.sh`), applies upstream's
`.github/patches/flutter_3.24.4_dropdown_menu_enableFilter.diff` to it, and
runs `flutter precache --linux`. It also downloads Flutter 3.22.3 into
`toolchains/flutter-3.22.3`, used only for bridge generation
(`SKIP_BRIDGE_TOOLS=1` skips it). The Dart package cache is
`toolchains/pub-cache`.

### 4. Sources

```bash
scripts/setup/fetch-sources.sh            # or: --dest DIR
```

Restores `hbb_common/`, `veestadesk/` and `veestadesk-server/` next to the
workspace: clones each public upstream repository (remote name `upstream`),
fetches the Veesta Desk branches from the bundles in `sources/`, checks out
`veestadesk` (client and server) and initialises the `libs/hbb_common`
submodule from the sibling fork. Existing checkouts are left alone; a
checkout with uncommitted changes on `veestadesk` makes it stop.

If you only need to (re)initialise the submodule of an existing checkout:

```bash
scripts/setup/init-submodules.sh                 # client and server
scripts/setup/init-submodules.sh veestadesk      # one repository
```

It runs `git -c protocol.file.allow=always submodule update --init
--recursive`; the `protocol.file.allow` setting is needed because the
submodule URL `../hbb_common` points at a local repository.

### 5. Native libraries (vcpkg)

```bash
scripts/setup/prepare-vcpkg.sh
```

- Installs CMake 4.3.0 into `toolchains/cmake-4.3.0` (a Python venv with the
  `cmake` wheel) and puts it first on `PATH` for vcpkg only. vcpkg at the
  pinned commit needs CMake ≥ 4.3; Ubuntu 24.04 ships 3.28.
- Clones vcpkg into `toolchains/vcpkg` (or `$VCPKG_ROOT`), checks out the
  pinned commit and bootstraps it.
- Runs `vcpkg install --triplet x64-linux` in the client directory, which
  builds the dependencies listed in `veestadesk/vcpkg.json` (aom,
  libjpeg-turbo, opus, libvpx, libyuv, ffmpeg, …) into
  `toolchains/vcpkg/installed/x64-linux`. A file binary cache in
  `toolchains/vcpkg-binary-cache` makes rebuilds fast.
- Sets `X_VCPKG_ASSET_SOURCES` to `scripts/setup/vcpkg-asset-fetch.sh`
  (unless you already set it). That helper downloads source archives
  normally, but when GitHub refuses an auto-generated
  `github.com/<owner>/<repo>/archive/<ref>.tar.gz` (HTTP 403 in this build
  environment, although `git clone` works) it recreates the tarball from a
  shallow git fetch with `git archive | gzip -n`, which is byte-identical.
  vcpkg still checks the SHA-512 pinned in each port, so a wrong result is
  rejected, never used.

The duration of this step was not recorded.

### 6. Build the client

```bash
scripts/build/build-client-linux.sh            # optional: SOURCE_DIR (default veestadesk/)
```

The script:

1. Links `veestadesk/target` to the shared cargo target directory
   `toolchains/cargo-target-client` (third-party crates are compiled once
   for every checkout of the client).
2. Checks that vcpkg is prepared.
3. Generates the Rust⇄Dart bridge with `scripts/build/generate-bridge.sh`
   (skipped if `SKIP_BRIDGE=1` and `src/bridge_generated.rs` already exists).
4. Builds the core library with Rust 1.75.0:

   ```bash
   cargo rustc --locked --lib --release \
         --features hwcodec,flutter,unix-file-copy-paste,drm,drm-wake \
         --crate-type cdylib
   ```

   Upstream CI edits `Cargo.toml` to build only the cdylib; `cargo rustc
   --crate-type cdylib` does the same without touching the manifest. The
   output is `target/release/liblibveestadesk.so`. Skipped with
   `SKIP_CARGO=1` (reuse an existing library); the feature list can be
   overridden with `CLIENT_FEATURES`.
5. `cd flutter && flutter pub get --enforce-lockfile` (Flutter 3.24.5).
6. `python3 ./build.py --flutter --skip-cargo`, which runs
   `flutter build linux --release`, builds and bundles `libdrmtap`, strips
   the library and packs the `.deb` with `dpkg-deb`.

Environment variables of the script:

| Variable | Default | Effect |
| --- | --- | --- |
| `CLIENT_FEATURES` | `hwcodec,flutter,unix-file-copy-paste,drm,drm-wake` | cargo feature list |
| `SKIP_CARGO` | unset | `1` = do not run cargo, reuse the existing core library |
| `SKIP_BRIDGE` | unset | `1` = do not regenerate the bridge if it exists |
| `DEB_ARCH` | `amd64` | architecture written into the package control file |

#### Bridge generation

`scripts/build/generate-bridge.sh [SOURCE_DIR]` follows upstream's
`bridge.yml`: with Flutter 3.22.3 on `PATH` it temporarily pins
`extended_text` to 13.0.0 in `flutter/pubspec.yaml`, applies
`.github/patches/flutter_3.22_bridge_pubspec.lock.diff`, runs `flutter pub
get --enforce-lockfile` and then

```bash
flutter_rust_bridge_codegen \
  --rust-input ./src/flutter_ffi.rs \
  --dart-output ./flutter/lib/generated_bridge.dart \
  --c-output ./flutter/macos/Runner/bridge_generated.h
```

It copies the header to `flutter/ios/Runner/` and restores `pubspec.yaml`
and `pubspec.lock` on exit. Outputs: `src/bridge_generated.rs`,
`src/bridge_generated.io.rs`, `flutter/lib/generated_bridge.dart`,
`flutter/lib/generated_bridge.freezed.dart`,
`flutter/{macos,ios}/Runner/bridge_generated.h`. Re-run it whenever
`src/flutter_ffi.rs` changes.

## Outputs

| Output | Location |
| --- | --- |
| Core library | `veestadesk/target/release/liblibveestadesk.so` (the target dir is `toolchains/cargo-target-client`) |
| Flutter bundle | `veestadesk/flutter/build/linux/x64/release/bundle/` (`veestadesk`, `lib/`, `data/`) |
| Debian package | `veestadesk/veestadesk-<version>.deb`, e.g. `veestadesk-1.5.6.deb` |

Release copies are in `artifacts/client/linux/` as
`veestadesk-<version>-linux-x86_64.deb` (and `.rpm`, `-suse.rpm`), with sizes
and SHA-256 in `artifacts/MANIFEST.md` and `artifacts/SHA256SUMS`.

Package contents and behaviour:

- package name `veestadesk`, version `1.5.6` (the product version), architecture `amd64`;
- application in `/usr/share/veestadesk/` (the executable, `lib/` with
  `libveestadesk.so`, `data/`), `libdrmtap` in `/usr/lib/veestadesk/`;
- desktop entries `veestadesk.desktop` and `veestadesk-link.desktop` (the
  latter registers the `veestadesk://` URL scheme), icons
  `veestadesk.png`/`veestadesk.svg`;
- the systemd unit is shipped as
  `/usr/share/veestadesk/files/systemd/veestadesk.service`;
- `postinst` creates the symlink `/usr/bin/veestadesk →
  /usr/share/veestadesk/veestadesk` and, **only if PID 1 is systemd**, copies
  the unit to `/usr/lib/systemd/system/`, enables and starts it. In a
  container without systemd it prints
  `ls: cannot read symbolic link '/proc/1/exe'` and skips the service setup;
  that is harmless.

Install it with:

```bash
sudo apt install ./veestadesk/veestadesk-1.5.6.deb     # resolves dependencies
# or: sudo dpkg -i veestadesk/veestadesk-1.5.6.deb
```

## Timings observed here

| Step | Time |
| --- | --- |
| Baseline (unmodified upstream) client, `cargo` step | 14 min (`Finished … in 14m 14s`), plus the Flutter build |
| Veesta Desk client, `cargo` step (shared target dir already warm from the baseline) | 7 min 29 s, plus the Flutter build |
| vcpkg dependencies, Flutter step | not recorded |

The first figure is from PROJECT_STATUS and the baseline build log, the
second from the branded build log (`/tmp/client-build.log` on the build
machine). A cold build will be closer to the first.

## Build-time settings (`VEESTADESK_*`)

The client compiles in the **company server** as its default (ID server
`vd.veesta.net:21116`, relay `vd.veesta.net:21117` and the server's public
key; used internally while the user's ID-server setting is empty, never shown
in Settings;
see [CLIENT_CONFIGURATION.md](CLIENT_CONFIGURATION.md#the-built-in-server)).
Every default can be replaced through environment variables that are read
**at compile time** (`option_env!`), so they must be set in the environment
of the cargo step, for example for another server:

```bash
export VEESTADESK_ID_SERVER=id.example.net
export VEESTADESK_RELAY_SERVER=id.example.net            # optional
export VEESTADESK_SERVER_PUBLIC_KEY="$(cat id_ed25519.pub)"
scripts/build/build-client-linux.sh
```

A variable set to the empty string removes the default (e.g.
`VEESTADESK_ID_SERVER=` builds a client with no built-in server); an unset
variable keeps it. The full list, with meanings and defaults:

| Variable | Default | Meaning |
| --- | --- | --- |
| `VEESTADESK_ID_SERVER` | `vd.veesta.net:21116` | ID/rendezvous server (`host` or `host:port`) |
| `VEESTADESK_ID_SERVER_2`, `VEESTADESK_ID_SERVER_3` | none | additional ID servers with the same key pair; the client registers with all and prefers the fastest |
| `VEESTADESK_RELAY_SERVER` | `vd.veesta.net:21117` | relay server; only used while the compiled-in ID server is used |
| `VEESTADESK_API_SERVER` | none | API server URL (also enables the account pages) |
| `VEESTADESK_SERVER_PUBLIC_KEY` | `b5I8qg5T2rx64RjCTC1UKl2DN3gxIxDGg2k6K0arFis=` | public key of that ID server (contents of `id_ed25519.pub`) |
| `VEESTADESK_UPDATE_BASE_URL` | `http://vd.veesta.net:21114/updates` | release tree for client updates; empty = updates off ([SELF_UPDATE.md](SELF_UPDATE.md)) |
| `VEESTADESK_UPDATE_GITHUB_REPO` | none | `owner/name`: shorthand for the base `https://github.com/owner/name` |
| `VEESTADESK_UPDATE_URL` | `<base>/latest.json` | explicit version-check URL |
| `VEESTADESK_UPDATE_PUBLIC_KEY` | the company release key (`tiL0rcwD…`) | base64 Ed25519 public key that signs update metadata |
| `VEESTADESK_UPDATE_KEY_ID` | `2026-ed25519-main` | key id of that signing key |
| `VEESTADESK_WEBSITE_URL` | `https://www.veesta.com` | product website |
| `VEESTADESK_SUPPORT_URL` | `https://www.veesta.com/docs/en/technical-support` | support page |
| `VEESTADESK_DOCS_URL` | `https://www.veesta.com/docs/en` | documentation base |
| `VEESTADESK_PRIVACY_URL` | `https://www.veesta.com/privacy.html` | privacy statement |
| `VEESTADESK_DOWNLOAD_URL` | `https://www.veesta.com/download` | download page |
| `VEESTADESK_SOURCE_URL` | none | where the AGPL Corresponding Source is offered (the About page's "Source code" link appears only when set) |

Replace `VEESTADESK_ID_SERVER` and `VEESTADESK_SERVER_PUBLIC_KEY` together.
See [CLIENT_CONFIGURATION.md](CLIENT_CONFIGURATION.md) for what each one does
at run time. `scripts/build/build-client-linux.sh` sets none of them, so its
`.deb` has the defaults above.

## glibc compatibility

The package was built on Ubuntu 24.04 (glibc 2.39) and links against that
system's libraries. `objdump -T` on `libveestadesk.so` shows symbol versions
up to `GLIBC_2.38`, and the package depends on Ubuntu 24.04-era packages
(`libgtk-3-0t64 | libgtk-3-0`, `libasound2t64 | libasound2`, …). Treat a
distribution at least as new as Ubuntu 24.04 as the requirement; it will not
start on, for example, Ubuntu 22.04 (glibc 2.35) or Debian 12 (glibc 2.36).
Upstream builds its Linux packages inside an older distribution container to
reach older systems; that was not done here. Only Ubuntu 24.04 was tested.

## Not covered

- RPM package: `rpm` is installed and upstream's `build.py` has RPM support,
  but no RPM was built.
- Client unit tests (`cargo test`, `flutter test`) had not been run and
  recorded at the time of writing (see PROJECT_STATUS).
- Other architectures (aarch64 etc.) and other platforms: not built here. For
  Windows see [BUILD_WINDOWS.md](BUILD_WINDOWS.md).

## Testing the result

After building the server too ([BUILD_SERVER.md](BUILD_SERVER.md)):

```bash
sudo scripts/test/integration-test.sh            # [--keep] [--deb FILE]
```

It installs the `.deb` if `veestadesk` is not installed yet (from `--deb`,
`artifacts/client/linux/` or the client directory), starts an isolated server
with a fresh key pair, runs a host client (root, Xvfb display `:91`) and a
controller client (user `veestatest`, which it creates, display `:92`) and
checks registration, a direct and a relayed session with the host's screen
visible, remote input, rejection of a wrong password and of a wrong server
key, changing the host's ID through the server (`--set-id`; the new ID
connects, the old one no longer does, another user cannot claim it), and
(step 8) that the default server `vd.veesta.net:21116` and its key are
compiled into the installed library with no upstream server. It writes the
test server into the host's configuration **before** starting the host, so a
test run never contacts the built-in company server. It needs root, a
non-loopback IPv4 address, and must not be run while a Veesta Desk service
is already running. Evidence goes to `reports/evidence/integration/`;
results: see `reports/TEST_REPORT.md`.

Branding screenshots (main window, Settings, Network, About; English and
Persian) are taken with `sudo scripts/test/screenshot-client.sh [--bundle
DIR] [--out DIR]`. It uses a throw-away home directory with no server
entered and runs the client in an empty network namespace (`unshare -n`,
hence root), so the Network page shows the empty fields a new user sees and
the run cannot reach the built-in server.

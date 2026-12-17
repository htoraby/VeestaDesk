# Building Veesta Desk for macOS, Android and iOS

> **Status: source changes reviewed, nothing built.** The rename of the macOS,
> Android and iOS sources was checked for internal consistency (identifiers,
> bundle/application ids, library names, URL scheme, method channels, launchd
> files). None of these platforms can be built in this project's Linux
> environment and none has been built, signed or run. There is no Veesta Desk
> workflow for them yet; the upstream jobs below (in
> `veestadesk/.github/workflows/flutter-build.yml`, renamed by the branding tool)
> are the reference. That file is only called by `flutter-nightly.yml` and
> `flutter-tag.yml`, both switched to manual runs; running it as is would also
> try to create GitHub releases and use signing secrets that do not exist.

## Identifiers (all platforms)

| Item | Value |
| --- | --- |
| Application / bundle id | `com.veesta.veestadesk` (Android `applicationId` and `namespace`, iOS and macOS `PRODUCT_BUNDLE_IDENTIFIER`) |
| Display name | `Veesta Desk` |
| Identifier name | `VeestaDesk` (macOS bundle `VeestaDesk.app`, executable `VeestaDesk`) |
| URL scheme | `veestadesk://` |
| Rust core library | crate `libveestadesk` → `liblibveestadesk.{so,a,dylib}`; on Android packaged as `libveestadesk.so` |
| Flutter method channel | `com.veesta.veestadesk/host` (macOS runner), Android keeps the upstream `mChannel` |
| Dart package | still `flutter_hbb` (internal import name, unchanged on purpose) |

## macOS

Upstream job: **`build-for-macOS`**.

| | x86_64 | arm64 |
| --- | --- | --- |
| Runner | `macos-26-intel` | `macos-26` |
| Rust | 1.81 (`MAC_RUST_VERSION`) | 1.81 |
| Flutter | 3.24.5 + dropdown patch | 3.44.9 (`FLUTTER_MACOS_ARM_VERSION`, sources patched on the fly by `.github/patches/apply_flutter_3.44_source_patches.sh`) |
| vcpkg triplet | `x64-osx` | `arm64-osx` (vcpkg commit `9e593bb1…`) |
| Minimum macOS | project default | 12.3 (set by the job) |
| Build | `./build.py --flutter --hwcodec --unix-file-copy-paste` | same + `--screencapturekit` |

Also: Xcode from the runner image, `brew install llvm create-dmg`, NASM 2.x
(not 3.x), `rcodesign` for notarisation. Output:
`flutter/build/macos/Build/Products/Release/VeestaDesk.app` with the daemon
binary `Contents/MacOS/service`, packed into `veestadesk-<version>-<arch>.dmg`.

Signing secrets the job expects: `MACOS_P12_BASE64`, `MACOS_P12_PASSWORD`
(Developer ID Application certificate, imported into `veestadesk.keychain`),
`MACOS_CODESIGN_IDENTITY`, `MACOS_NOTARIZE_JSON` (App Store Connect API key for
`rcodesign notary-submit`). Without them only an unsigned DMG is produced; an
unsigned, un-notarised app is blocked by Gatekeeper and cannot be granted
Screen Recording / Accessibility permissions in a stable way. A Developer ID
and notarisation are effectively required for distribution. The project file
still contains the upstream team id `DEVELOPMENT_TEAM = HZF9JMC8YN`; replace it
with the Veesta team id.

What was changed for Veesta Desk: product `VeestaDesk.app` and
`liblibveestadesk.dylib` references in `Runner.xcodeproj` and the scheme;
`Configs/AppInfo.xcconfig` (`PRODUCT_NAME = VeestaDesk`, bundle id
`com.veesta.veestadesk`, copyright line naming RustDesk as the origin);
`Info.plist` (URL scheme `veestadesk`, `CFBundleDisplayName` "Veesta Desk");
`MainMenu.xib` (`customModule="VeestaDesk"`); `MainFlutterWindow.swift`
(`veestadesk_core_main`, channel `com.veesta.veestadesk/host`); the launchd
templates in `src/platform/privileges_scripts/` (labels
`com.veesta.VeestaDesk_service` / `com.veesta.VeestaDesk_server`, paths
`/Applications/VeestaDesk.app/...`, logs `/var/log/veestadesk_service.*`),
which `src/platform/macos.rs` (`correct_app_name`, `write_plists`) installs as
`/Library/LaunchDaemons/com.veesta.VeestaDesk_service.plist` and
`/Library/LaunchAgents/com.veesta.VeestaDesk_server.plist`. Preferences live in
`~/Library/Preferences/com.veesta.VeestaDesk/`.

## Android

Upstream jobs: **`build-veestadesk-android`** (per ABI: `aarch64-linux-android`,
`armv7-linux-androideabi`, `x86_64-linux-android`) and
**`build-veestadesk-android-universal`**.

| Item | Value |
| --- | --- |
| Runner | `ubuntu-24.04` |
| Rust | 1.75, `cargo-ndk` 3.1.2 (`flutter/ndk_*.sh`, `--platform 21`) |
| NDK | r28c (`nttld/setup-ndk`) |
| Flutter | 3.24.5 (`ANDROID_FLUTTER_VERSION`) + dropdown patch |
| Java | OpenJDK 17 |
| Native deps | vcpkg `9e593bb1…` via `flutter/build_android_deps.sh <abi>` |
| SDK levels | `compileSdk`/`targetSdk` 36, `minSdk` 22 |
| Build | `liblibveestadesk.so` copied to `flutter/android/app/src/main/jniLibs/<abi>/libveestadesk.so` with `libc++_shared.so`, then `flutter build apk --release --target-platform … --split-per-abi` |

Signing secrets the job expects: `ANDROID_SIGNING_KEY` (base64 keystore),
`ANDROID_ALIAS`, `ANDROID_KEY_STORE_PASSWORD`, `ANDROID_KEY_PASSWORD`
(`r0adkll/sign-android-release`). Without them the APK is unsigned and cannot be
installed. Create a new Veesta Desk release keystore and keep it safe: the
application id changed, so Veesta Desk is a different app from RustDesk on the
device and can be installed next to it, and every update must be signed with
the same key.

What was changed: Kotlin sources moved to
`app/src/main/kotlin/com/veesta/veestadesk/` with `package com.veesta.veestadesk`
(except `KeyboardKeyEventMapper.kt`, which is `package hbb` upstream and
unchanged); `namespace`/`applicationId` `com.veesta.veestadesk`; manifests
(main/debug/profile) package, label "Veesta Desk", input service label, boot
action `com.veesta.veestadesk.DEBUG_BOOT_COMPLETED`, URL scheme `veestadesk`;
`System.loadLibrary("veestadesk")` in `ffi.kt`; `res/values/strings.xml`;
notification channel "Veesta Desk Service". The JNI entry points are
`Java_ffi_FFI_*` (Kotlin `object ffi.FFI`), which do not contain the package
name, so no Rust symbol had to change; no Rust code looks up a
`com/veesta/...` class. The marker `/@rustdesk/` used on the file-transfer
channel is a peer-protocol value and stays. ProGuard rules contain no package
names. There is no `google-services.json`. F-Droid metadata
(`fastlane/metadata/android/*`) is rebranded, but Veesta Desk is not on F-Droid;
`flutter/build_fdroid.sh` still reads version information from the upstream
release and the `fdroid.yml` workflow is manual-only.

## iOS

Upstream job: **`build-veestadesk-ios`** (`macos-latest`, target
`aarch64-apple-ios`, vcpkg triplet `arm64-ios`, Rust 1.75, Flutter 3.24.5 +
dropdown patch). It builds the static library
`target/aarch64-apple-ios/release/liblibveestadesk.a` (`flutter/ios_arm64.sh`)
and runs `flutter build ipa --release --no-codesign`; upstream does not upload
or publish the IPA.

Signing/provisioning: an Apple Developer Program membership, an App ID for
`com.veesta.veestadesk` (capabilities used by `Runner.entitlements`: push
notifications `aps-environment`, Access WiFi Information), an iOS distribution
certificate and an App Store provisioning profile. `flutter/ios/exportOptions.plist`
maps `com.veesta.veestadesk` to a profile named
`veestadesk-ios-prod-app-store` and still carries the upstream `teamID`
(`HZF9JMC8YN`), as does `DEVELOPMENT_TEAM` in `Runner.xcodeproj`; both must be
replaced with the Veesta team id. No signing secrets are wired into the
upstream job (it builds with `--no-codesign`).

What was changed: `PRODUCT_BUNDLE_IDENTIFIER` `com.veesta.veestadesk` (all three
configurations; upstream used `com.carriez.flutterHbb`), static library
`liblibveestadesk.a` references, `Info.plist` display name/bundle name
"Veesta Desk", URL scheme `veestadesk` (`CFBundleURLName`
`com.veesta.veestadesk`), `exportOptions.plist` profile mapping.

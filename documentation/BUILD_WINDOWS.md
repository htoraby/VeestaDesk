# Building Veesta Desk for Windows

> **Status: built on GitHub Actions, not tested on Windows.** The workspace
> workflow `.github/workflows/build-windows.yml` produced the installer `.exe`,
> the `.msi` and the portable zip on a `windows-2022` runner on 2026-12-18 (run
> 4; see `reports/BUILD_REPORT.md` for the three fixes it took). The build was
> compiled and `veestadesk.exe --version` checked on the runner; nobody has
> installed or used it on Windows yet, and the files are unsigned. The copy of
> the workflow inside the client repository
> (`.github/workflows/veestadesk-windows.yml`) has not been executed.
>
> **32-bit (x86) client: workflow added; result pending — see
> `reports/BUILD_REPORT.md`.** See [section 2.1](#21-32-bit-windows-sciter-ui).

## 1. Why a Windows machine is required

The Rust core could in principle be cross-compiled for `x86_64-pc-windows-msvc`,
but the client is a Flutter desktop application and **Flutter cannot build
Windows desktop targets from Linux** (`flutter build windows` only runs on
Windows; it needs MSVC, the Windows SDK and the Windows Flutter engine). The MSI
is built with WiX/MSBuild and native C++ custom actions, which also need Visual
Studio. A native Windows machine or a GitHub-hosted `windows-2022` runner is
therefore required. Nothing for Windows can be built in the Linux build
environment of this project.

## 2. The CI workflows

| Workflow | Repository | Trigger |
| --- | --- | --- |
| `.github/workflows/veestadesk-windows.yml` | client (`veestadesk`) | manual (`workflow_dispatch`) and tags `v*` |
| `.github/workflows/build-windows.yml` | workspace (`VeestaDesk`) | manual (`workflow_dispatch`, once the file is on the default branch) and a push to a `claude/**` branch that changes `.github/windows-build.trigger` |

Both perform the same x64 build; the workspace workflow also has the 32-bit
job `build-windows-x86` ([2.1](#21-32-bit-windows-sciter-ui)). The workspace variant first runs
`scripts/setup/fetch-sources.sh`, which clones upstream RustDesk 1.5.5 and
applies the Veesta Desk commits (product version 1.5.6, set in the workflow's
`VERSION` variable by `scripts/release/set-version.sh`) from `sources/veestadesk-client.bundle` (and the
`hbb_common` fork from `sources/hbb_common.bundle`), then builds inside
`veestadesk/`. The two files duplicate their steps; keep them in step.

Optional inputs (compiled into the client, see `libs/hbb_common/src/branding.rs`):

| Input | Build environment variable |
| --- | --- |
| `id_server` | `VEESTADESK_ID_SERVER` |
| `relay_server` | `VEESTADESK_RELAY_SERVER` |
| `server_public_key` | `VEESTADESK_SERVER_PUBLIC_KEY` |

The source defaults are the company server (`vd.veesta.net:21116`, relay
`vd.veesta.net:21117`, its public key; see
[CLIENT_CONFIGURATION.md](CLIENT_CONFIGURATION.md#the-built-in-server)) and
the company update tree and release key (`VEESTADESK_UPDATE_BASE_URL`,
`VEESTADESK_UPDATE_PUBLIC_KEY`, `VEESTADESK_UPDATE_KEY_ID`; see
[SELF_UPDATE.md](SELF_UPDATE.md#8-build-time-switches)). The workflows have no
inputs for the update variables, so their builds always use the defaults.
The workflows do not sign updates; the signed update bundle is made
afterwards with `scripts/release/make-update-bundle.sh`
([SELF_UPDATE.md](SELF_UPDATE.md#4-publishing-a-release--checklist)).
The workflows set the build variables only for inputs that are not empty
(an empty variable would *remove* the compiled-in default), so a run with
the inputs left empty, including one started by a push, keeps the built-in
server.

x64 jobs (both workflows):

1. **generate-bridge** (`ubuntu-22.04`): `flutter_rust_bridge_codegen` 1.80.1,
   `cargo-expand` 1.0.95, Flutter 3.22.3, Rust 1.75 – the default variant of
   upstream `bridge.yml`.
2. **build-topmost-window** (`windows-2022`): builds `WindowInjection.dll` from
   the third-party `rustdesk-org/RustDeskTempTopMostWindow` at commit
   `ecd8d6a1…` (privacy mode helper), as upstream does.
3. **build-windows** (`windows-2022`): the x64 path of upstream
   `build-for-windows-flutter` – LLVM, Flutter + patch + upstream engine,
   vcpkg dependencies, `build.py --portable --flutter --skip-portable-pack
   --hwcodec --vram`, the hash-pinned `usbmmidd_v2` virtual display driver and
   printer driver downloads, the portable self-extractor
   (`libs/portable/generate.py`) and the MSI (`res/msi`).

Repository access: in the client repository the submodule `libs/hbb_common` has
the relative URL `../hbb_common`, i.e. a sibling repository `hbb_common`
(branch `veestadesk-client`) under the same owner must exist on GitHub. If it is
private, add a secret `SUBMODULES_TOKEN` with read access to it.

### Expected artifacts

| Artifact (GitHub zips each one) | Content |
| --- | --- |
| `veestadesk-windows-x64.exe` | `veestadesk-<version>-x86_64.exe` (e.g. `veestadesk-1.5.6-x86_64.exe`) – portable self-extracting executable; it can run portable or install |
| `veestadesk-windows-x64.msi` | `veestadesk-<version>-x86_64.msi` – MSI package |
| `veestadesk-windows-x64-portable.zip` | the unpacked build directory (`veestadesk.exe`, `libveestadesk.dll`, Flutter files, drivers) |

Upstream's arm64 build (`windows-11-arm`, Flutter 3.44.9) and the MSI/packer
*templates* for custom clients are not built.

### 2.1 32-bit Windows (Sciter UI)

**Status: workflow added; result pending — see `reports/BUILD_REPORT.md`.**

Flutter has no 32-bit Windows target. As upstream does (job
`build-for-windows-sciter` in `flutter-build.yml`), the x86 client therefore
uses the **legacy Sciter UI** (`src/ui/*.tis`): it looks different from the
Flutter UI and has fewer features. It is built by a second job,
`build-windows-x86`, in the workspace workflow
`.github/workflows/build-windows.yml` (independent of the x64 jobs; not in the
client repository's workflow):

- Rust `nightly-2023-10-13`, host toolchain `i686-pc-windows-msvc`
  (`sciter-rs` needs nightly for `abi_thiscall`), 32-bit LLVM 15.0.6, vcpkg
  triplet `x86-windows-static`;
- `res/inline-sciter.py`, then `sciter-rs` switched to branch `dyn_x86` at a
  pinned commit, then `cargo build --locked --features inline,vram,hwcodec
  --release --bins`;
- the third-party, proprietary **`sciter.dll`** (x32) is **downloaded at
  build time** from `c-smile/sciter-sdk` at a pinned commit and checked
  against a pinned SHA-256; it is shipped next to `veestadesk.exe` (see
  [LICENSE_COMPLIANCE.md](LICENSE_COMPLIANCE.md) before distributing);
- the `usbmmidd_v2` virtual display driver (x64 files kept, as upstream: a
  32-bit process cannot install the driver on 64-bit Windows);
- checks that `veestadesk.exe`, `sciter.dll` and the self-extractor are
  32-bit PE files and that `--version` reports the product version (1.5.6);
- no MSI, no signing.

| Artifact | Content |
| --- | --- |
| `veestadesk-windows-x86` | `veestadesk-windows-x86.exe` — self-extracting executable (Sciter UI) |
| `veestadesk-windows-x86-portable.zip` | the unpacked build directory, including `sciter.dll` |

Differences visible to users of the x86 build: it has the older Sciter look
and fewer features than the Flutter UI. Its About box matches the Flutter one
(version, fingerprint, Privacy, Website, optional "Source code" link) plus
the credit line the Sciter engine asks for; links come from the same
build-time URLs, and the account entries are hidden without an API server
(`src/ui.rs`, `src/ui/index.tis`). The self-updater looks for
artifacts with arch `x86` and format `exe` for this build
(`veestadesk-<version>-x86-sciter.exe` in the update tree). Upstream's
download code in the Sciter UI was removed: its notice only opens the
download page, and installation is done by the same Rust updater as on x64
when "Auto update" is on.

## 3. Prerequisites for a local build on Windows

Taken from the upstream job (`flutter-build.yml`, `build-for-windows-flutter`):

| Tool | Version / note |
| --- | --- |
| Windows | 10/11 x64 (CI: `windows-2022` image) |
| Visual Studio 2022 | "Desktop development with C++" workload (MSVC v143, Windows 10/11 SDK, C++ ATL for the custom actions); MSBuild on `PATH` |
| Rust | **1.75** with the MSVC toolchain (`rustup toolchain install 1.75-x86_64-pc-windows-msvc`, component `rustfmt`). Newer Rust is not used upstream (sciter ABI, i128 layout change in 1.78) |
| Flutter | **3.24.5** stable, x64, with `.github/patches/flutter_3.24.4_dropdown_menu_enableFilter.diff` applied in the Flutter SDK (`git apply` in the SDK root). Upstream also replaces `bin/cache/artifacts/engine/windows-x64-release` with `https://github.com/rustdesk/engine/releases/download/main/windows-x64-release.zip` (SHA-256 `ec8cabf3…110036e`) after `flutter precache --windows` |
| Bridge generator | Flutter 3.22.3 + `flutter_rust_bridge_codegen` 1.80.1 + `cargo-expand` 1.0.95 (can run on Linux; copy the generated files) |
| vcpkg | commit `9e593bb18ea69cc5095e012465dcd675a822ed0d` (2026.07.29); triplet **`x64-windows-static`** (also as `VCPKG_DEFAULT_HOST_TRIPLET`); `VCPKG_ROOT` set; `vcpkg install --triplet x64-windows-static` in the client root (uses `vcpkg.json`) |
| LLVM / Clang | **15.0.6** (for bindgen; `LIBCLANG_PATH`) |
| Python | 3.x with `pip` (`brotli` for the portable packer) |
| WiX | **4.0.5** – restored automatically by NuGet/MSBuild from `res/msi` (`WixToolset.Sdk/4.0.5`, `WixToolset.*.wixext 4.0.5`, `WixToolset.DUtil/WcaUtil 4.0.5`); `nuget` on `PATH` |

Steps (PowerShell, client root), mirroring the workflow:

```powershell
flutter pub get --enforce-lockfile            # in flutter\
python3 .\build.py --portable --flutter --skip-portable-pack --hwcodec --vram
mv .\flutter\build\windows\x64\runner\Release .\veestadesk
# optional: usbmmidd_v2, printer driver, WindowInjection.dll -> .\veestadesk (see workflow)
cd libs\portable; pip3 install -r requirements.txt
python3 .\generate.py -f ..\..\veestadesk\ -o . -e ..\..\veestadesk\veestadesk.exe   # -> target\release\veestadesk-portable-packer.exe
cd ..\..\res\msi
python preprocess.py --arp -d ..\..\veestadesk
nuget restore msi.sln
msbuild msi.sln -p:Configuration=Release -p:Platform=x64 /p:TargetVersion=Windows10
```

`preprocess.py` rewrites files under `res/msi` in place; reset them with
`git checkout -- res/msi` before building again.

## 4. Signing

None is configured. Upstream signs every executable/DLL, the self-extractor and
the MSI through a private signing service (`res/job.py sign_files`, secrets
`SIGN_BASE_URL`, `SIGN_SECRET_KEY`); those steps were removed. Consequences:
SmartScreen warnings on download and first start, possible anti-virus
detections of the self-extractor, and no publisher name in UAC prompts.

To add signing: obtain an Authenticode code-signing certificate (an EV or
Azure Trusted Signing account avoids most SmartScreen reputation problems),
store it as repository secrets, and sign (`signtool sign /fd sha256 /tr
<timestamp-url> /td sha256 …`) at the same three points upstream does: the
files in `./veestadesk` before packing, then the self-extracting exe and the MSI
in `./SignOutput`. Do not sign or modify the third-party driver files
(`drivers\RustDeskPrinterDriver`, `usbmmidd_v2`); they are signed by their
vendors.

## 5. What gets installed

| Item | Value |
| --- | --- |
| Install directory | `C:\Program Files\VeestaDesk\` (`VeestaDesk.exe`, `libveestadesk.dll`, …) |
| Windows service | name `VeestaDesk`, display name `VeestaDesk Service`, command `"…\VeestaDesk.exe" --service`, automatic start |
| URL scheme | `veestadesk://` (`HKCR\veestadesk`) |
| Registry | `HKCR\.veestadesk` (install folder, firewall/shortcut/printer choices); `HKLM\Software\VeestaDesk\InstallState\VeestaDesk` (MSI); `HKLM\Software\Microsoft\Windows\CurrentVersion\Uninstall\VeestaDesk` (exe installer); `HKCU\Software\VeestaDesk` (shortcut key paths) |
| Firewall rules | `VeestaDesk Service` (in and out) |
| Shortcuts | Start menu / desktop `Veesta Desk` (MSI) or `VeestaDesk` (exe installer); startup `VeestaDesk Tray` |
| Printer (optional) | `VeestaDesk Printer` using the third-party driver `RustDesk v4 Printer Driver` |
| Data | `%APPDATA%\VeestaDesk\config\`, `C:\ProgramData\VeestaDesk\`; portable mode extracts to `%LOCALAPPDATA%\veestadesk\` |
| MSI upgrade code | derived from the app name (`uuid5(OID, "VeestaDesk.exe")`), different from RustDesk's |

**Coexistence with RustDesk:** every name above differs from RustDesk's
(`RustDesk` service, `C:\Program Files\RustDesk`, `rustdesk://`, other registry
keys and upgrade code), so both can be installed side by side. Shared,
third-party components are the exception: the printer driver
`RustDesk v4 Printer Driver`, the virtual display drivers
(`RustDeskIddDriver`, `usbmmidd`) and the privacy-mode window class are the same
for both products. Uninstalling one product tries to remove the shared printer
driver; Windows refuses while the other product's printer uses it. This has not
been tested.

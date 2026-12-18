# Building Veesta Desk for Windows

> **Status: built on GitHub Actions, not tested on Windows.** The workspace
> workflow `.github/workflows/build-windows.yml` produced the installer `.exe`,
> the `.msi` and the portable zip on a `windows-2022` runner on 2026-12-18 (run
> 4; see `reports/BUILD_REPORT.md` for the three fixes it took). The build was
> compiled and `veestadesk.exe --version` checked on the runner; nobody has
> installed or used it on Windows yet, and the files are unsigned. The copy of
> the workflow inside the client repository
> (`.github/workflows/veestadesk-windows.yml`) has not been executed.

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
| `.github/workflows/build-windows.yml` | workspace (`VeestaDesk`) | manual only |

Both perform the same build. The workspace variant first runs
`scripts/setup/fetch-sources.sh`, which clones upstream RustDesk 1.5.5 and
applies the Veesta Desk commits from `sources/veestadesk-client.bundle` (and the
`hbb_common` fork from `sources/hbb_common.bundle`), then builds inside
`veestadesk/`. The two files duplicate their steps; keep them in step.

Optional inputs (compiled into the client, see `libs/hbb_common/src/branding.rs`):

| Input | Build environment variable |
| --- | --- |
| `id_server` | `VEESTADESK_ID_SERVER` |
| `relay_server` | `VEESTADESK_RELAY_SERVER` |
| `server_public_key` | `VEESTADESK_SERVER_PUBLIC_KEY` |

Left empty, the client contains no server and has to be configured by the user.

Jobs (both workflows):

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
| `veestadesk-windows-x64.exe` | `veestadesk-1.5.5-x86_64.exe` – portable self-extracting executable; it can run portable or install |
| `veestadesk-windows-x64.msi` | `veestadesk-1.5.5-x86_64.msi` – MSI package |
| `veestadesk-windows-x64-portable.zip` | the unpacked build directory (`veestadesk.exe`, `libveestadesk.dll`, Flutter files, drivers) |

Upstream's arm64 build (`windows-11-arm`, Flutter 3.44.9), the 32-bit Sciter
build and the MSI/packer *templates* for custom clients are not built.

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

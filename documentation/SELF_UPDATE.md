# Client self-update

Since 2026-12-19 (client version 1.5.6) Veesta Desk clients learn about new
versions from the **company server** and, on Windows, install them
themselves. This document explains how that works, how to publish a release,
how to look after the release key, and what to do when something does not
work.

> **Test status.** What was run and what passed is recorded in
> [`reports/TEST_REPORT.md`](../reports/TEST_REPORT.md) (the update test is
> `scripts/test/update-e2e-test.sh`, evidence in `reports/evidence/update/`).
> That test runs on Linux, so it covers the version check, the server's file
> service and the "new version" notice, but **not** downloading and
> installing an update on Windows. Try the first real release on one Windows
> machine before relying on it.

## 1. How it works

When the client starts (with Auto update on, the installed Windows client
also checks again about once a day while no session is open), it makes a
plain HTTP `GET` of
`http://vd.veesta.net:21114/updates/latest.json`. **No device data is sent**:
no ID, no fingerprint, no operating-system details — just the request for that
file. The file names the newest release, for example
`{"url": "http://vd.veesta.net:21114/updates/releases/tag/1.5.7"}`. If that
version is higher than the one running, the main window shows the
"new version" notice. What happens next depends on the platform:

- **Windows, installed client:** the notice has an **Update** button (and a
  *Changelog* link to the release page). The client downloads the signed
  metadata `veestadesk-update.json` and its signature
  `veestadesk-update.json.sig`, checks the signature with the **release key
  compiled into the client**, picks the installer meant for it, downloads it,
  checks its **size and SHA-256** against the signed metadata, and only then
  installs it. With **Settings → General → Auto update** turned on, it does
  this by itself without waiting for the click (it waits while a remote
  session is open).
  - A client installed from the **MSI** asks for the `.msi`; one installed
    with the `.exe` installer asks for the `.exe`.
  - The **32-bit** (Sciter) build asks for its own 32-bit `.exe`. Its
    notice has no Update button (it opens the download page); it installs
    updates only with **Auto update** turned on in its menu.
- **Linux:** the notice and a **Download** button that opens the download
  page (`https://www.veesta.com/download`). There is **no self-install on
  Linux**; users install the new `.deb`/`.rpm` themselves.
- **Windows portable (not installed):** like Linux — notice and Download
  button only.

Users can turn the check off with **Settings → General → Check for software
update on startup**.

Clients of version **1.5.5 and older do not have this**: they never check.
Every installation of 1.5.5 must be upgraded **by hand once** (install the
1.5.6 or later package over it); from then on it updates itself.

The server side is part of `veestadesk-hbbs`: besides the ID service it runs a
small, read-only web listener on **TCP 21114** that hands out the files in
`/var/lib/veestadesk-server/updates/`. No separate web server is needed.

## 2. The release tree

Everything below `http://vd.veesta.net:21114/updates` (the "base"):

```text
<base>/latest.json                                            {"url": "<base>/releases/tag/X.Y.Z"}
<base>/releases/tag/X.Y.Z/                                    release page for people (index.html)
<base>/releases/download/X.Y.Z/veestadesk-update.json         signed metadata
<base>/releases/download/X.Y.Z/veestadesk-update.json.sig     its Ed25519 signature
<base>/releases/download/X.Y.Z/veestadesk-X.Y.Z-x86_64.exe    Windows 64-bit installer
<base>/releases/download/X.Y.Z/veestadesk-X.Y.Z-x86_64.msi    Windows 64-bit MSI
<base>/releases/download/X.Y.Z/veestadesk-X.Y.Z-x86-sciter.exe  Windows 32-bit installer
```

`latest.json` decides what clients are offered. The client refuses any URL
that is not exactly below the base it was built with (same scheme, host and
port). This is the same layout GitHub Releases use, so a build can also be
pointed at a GitHub repository instead (section 8).

You never write these files by hand: `scripts/release/make-update-bundle.sh`
builds them into one `.tar.gz` and the server's `publish-update.sh` installs
it (section 4).

## 3. The release key

Every update is signed with the **Veesta Desk release key** (Ed25519). It was
created for the owner on 2026-12-19.

| Part | Where it is |
| --- | --- |
| Public half | compiled into every client: `DEFAULT_UPDATE_PUBLIC_KEY` in `hbb_common/src/branding.rs` (`tiL0rcwDV/C5RsIE7ytMTrDYsAsulMSYJ/GWlOXRho4=`) |
| Key id | `2026-ed25519-main` (`DEFAULT_UPDATE_KEY_ID`) |
| **Secret half** (the "seed", base64 of 32 bytes) | **held by the owner only.** It is not in this repository, not on the server and not in any build environment. |

**Where to keep the secret half**

- An **offline backup**: for example a password manager plus a printed or
  USB copy in a safe. Keep at least two copies in different places.
- Only if a CI job should sign releases in future: a GitHub Actions
  **secret** named `VEESTADESK_UPDATE_ED25519_SEED` (repository Settings →
  Secrets and variables → Actions). No workflow uses it yet.
- Never in a file in the repository, on the update server, in a chat or in an
  e-mail you keep. The repository is public.

When a release is signed, the key is passed in the environment variable
`VEESTADESK_UPDATE_ED25519_SEED` for that one command and is never written to
disk.

**If it is lost:** no further update can be published. Installed clients only
trust this key, so every installation would have to be updated **by hand**
with a client that contains a new key.

**If it leaks:** anyone who has it *and* can tamper with the network between
a client and the server, or with the server itself, could push their own
software to every client. Treat it like a root password. If you suspect a
leak, rotate the key at once (below) and take `latest.json` offline until the
rotation release is ready.

**How to rotate it** (new key):

1. Create a new key pair (ask a developer; `generate_update_metadata.py` in
   `veestadesk/res/update/` documents the format).
2. Put the new public key and a new key id into `branding.rs`
   (`DEFAULT_UPDATE_PUBLIC_KEY`, `DEFAULT_UPDATE_KEY_ID`) and build a release.
3. Sign **that** release with the **old** key (clients only trust the old one
   yet) and publish it. `make-update-bundle.sh` checks the signature against
   the public key in `branding.rs`, so this one release must be signed and
   checked by hand with the old public key (developer task).
4. Leave that release as the latest for a good while, so every client picks
   it up. Clients that skip it cannot verify later releases.
5. From then on sign with the new key. Destroy the old one only when no
   client of the old line is expected any more.

## 4. Publishing a release — checklist

Replace `X.Y.Z` with the new version throughout.

**a. Set the version.** It must be **higher** than what clients run (three
plain numbers, compared numerically: `1.5.10` is higher than `1.5.9`):

```bash
scripts/release/set-version.sh X.Y.Z
```

It writes the version into the client's crates, Flutter, Linux packaging and
the CI workflows. Commit the result in the client repository and export the
sources (`scripts/release/export-sources.sh`), then commit and push the
workspace repository.

**b. Build.**
- Windows: start the workspace workflow `.github/workflows/build-windows.yml`
  by changing `.github/windows-build.trigger` (any edit, e.g. a new line
  `run: N (version X.Y.Z)`) and pushing, or with "Run workflow" on GitHub
  once the workflow is on the default branch. See
  [BUILD_WINDOWS.md](BUILD_WINDOWS.md).
- Linux: `scripts/build/build-client-linux.sh` and the packaging steps in
  [BUILD_LINUX.md](BUILD_LINUX.md).

**c. Collect the Windows files.** Download the run's artifacts from GitHub
(each comes as a `.zip`) and put the installers into `artifacts/client/windows/`
under these names:

| File in `artifacts/client/windows/` | Taken from artifact | Offered to |
| --- | --- | --- |
| `veestadesk-windows-x64.exe` | `veestadesk-windows-x64.exe` (contains `veestadesk-X.Y.Z-x86_64.exe`) | 64-bit, installed with the exe |
| `veestadesk-windows-x64.msi` | `veestadesk-windows-x64.msi` (contains `veestadesk-X.Y.Z-x86_64.msi`) | 64-bit, installed with the MSI |
| `veestadesk-windows-x86.exe` | `veestadesk-windows-x86` | 32-bit build |

A missing file is left out of the release with a note (those clients then
see the notice but get no installer).

**d. Make the signed bundle.** On a machine that has the workspace (not on
the server), with the secret key in the environment for this one command:

```bash
VEESTADESK_UPDATE_ED25519_SEED='<secret, base64>' \
  scripts/release/make-update-bundle.sh --version X.Y.Z
```

Typing a space before the command keeps it out of the shell history in most
shells (`HISTCONTROL=ignorespace`). The script signs the metadata, checks the
signature with the public key compiled into the clients (a wrong secret key
stops it here), and writes:

- `artifacts/updates/veestadesk-update-bundle-X.Y.Z.tar.gz`
- `artifacts/updates/veestadesk-update-bundle-X.Y.Z.tar.gz.sha256`

Options: `--no-latest` (bundle without `latest.json`, i.e. upload the files
but do not offer them yet), `--win-dir DIR`, `--out DIR`, `--base-url URL`
(only for builds made with another base).

The bundle contains only public files (installers, metadata, signature);
committing and pushing it is fine.

**e. Publish on the server.** On the server, either fetch the bundle from
GitHub directly:

```bash
sudo /opt/veestadesk-server/deploy/publish-update.sh \
  --sha256 <the hex value from the .sha256 file> \
  https://github.com/htoraby/VeestaDesk/raw/<branch>/artifacts/updates/veestadesk-update-bundle-X.Y.Z.tar.gz
```

(`<branch>` is the branch the bundle was pushed to.) Or copy it over and
publish the file:

```bash
scp artifacts/updates/veestadesk-update-bundle-X.Y.Z.tar.gz <user>@vd.veesta.net:/tmp/
# on the server:
sudo /opt/veestadesk-server/deploy/publish-update.sh /tmp/veestadesk-update-bundle-X.Y.Z.tar.gz
```

`--sha256` is optional but recommended for downloads. The script checks the
whole bundle before it changes anything, installs the release directory, and
switches `latest.json` **last**, in one step, so clients never see a
half-published release. No restart is needed.

Other commands of `publish-update.sh`:

| Command | Effect |
| --- | --- |
| `--list` | show the published releases and which one `latest.json` names |
| `--keep-latest BUNDLE` | publish the files without offering them yet (staging; test the download links first) |
| `--set-latest X.Y.Z` | make an already published release the one offered (works for releases published with this script, which keeps their `latest.json`) |
| `--remove X.Y.Z` | delete a published release (refused for the one `latest.json` names) |
| `--replace BUNDLE` | overwrite a release that is already published |

**Clients never downgrade.** `--set-latest` to an older version only stops
offering a bad release to clients that do not have it yet; clients that
already installed it stay on it until a higher version is published. To fix
a bad release, publish a new, higher version.

**f. Verify** from any machine:

```bash
curl http://vd.veesta.net:21114/updates/latest.json
# {"url":"http://vd.veesta.net:21114/updates/releases/tag/X.Y.Z"}
```

Open `http://vd.veesta.net:21114/updates/releases/tag/X.Y.Z/` in a browser to
see the release page with the files and their SHA-256. Then start a client of
an older version and look for the notice.

**g. Linux.** Linux clients only get the notice, which opens
`https://www.veesta.com/download`. Put the new `.deb`/`.rpm` there (or hand
them out otherwise); they are not part of the update bundle.

## 5. Server requirements

- **Server package of 2026-12-19 or later.** Check:
  `ls /opt/veestadesk-server/deploy/publish-update.sh` must exist, and
  `/opt/veestadesk-server/bin/veestadesk-hbbs --help` must list
  `--updates-dir`. An older installation is brought up to date with
  `scripts/release/server-upgrade.sh`
  ([SERVER_INSTALLATION.md](SERVER_INSTALLATION.md#updating-or-migrating-an-existing-server-in-one-step)).
- **TCP 21114 open** in the server's firewall **and** in the hosting
  provider's security group / cloud firewall, inbound from anywhere:
  `sudo ufw allow 21114/tcp`. The scripts do not change firewalls.
- **Disk space:** about **70 MB per release** in
  `/var/lib/veestadesk-server/updates/`. Remove old releases with
  `--remove X.Y.Z` (keep the one `latest.json` names).
- **Backups:** `backup.sh` leaves `updates/` out; use
  `backup.sh --with-updates` to include it, or simply keep the bundles and
  re-publish them.
- **Turning it off:** add `--updates-dir none` to `HBBS_EXTRA_ARGS` in
  `/etc/veestadesk-server/veestadesk-server.conf`
  (`HBBS_EXTRA_ARGS=--updates-dir none`) and restart
  (`sudo /opt/veestadesk-server/deploy/restart.sh`). Port 21114 is then
  closed and clients simply find no update.

## 6. Security notes

- **The files are public.** Anyone can download the installers and the
  metadata. Never put a key or any other secret into `updates/`.
- **Integrity comes from the signature, not from the transport.** The tree is
  served over plain HTTP. That is acceptable because the client trusts
  nothing it downloads until the metadata signature has been verified with
  the compiled-in release key, and runs an installer only if its size and
  SHA-256 match the signed metadata.
- **What someone on the network (or who took over the server) can do:**
  delay or block updates, or keep offering an old release.
- **What they cannot do without the secret key:** make a client install
  unsigned or modified software, or make it go back to an older version.
- The version check itself sends nothing about the device.
- **Optional hardening later:** put the tree behind HTTPS (for example a
  reverse proxy with a certificate for `vd.veesta.net`) and build clients with
  `VEESTADESK_UPDATE_BASE_URL=https://...`. Clients built with the HTTP base
  keep using HTTP, so publish to both until they have updated.

## 7. Which clients update

| Client | Updates? |
| --- | --- |
| 1.5.5 or older | No. Upgrade by hand once. |
| 1.5.6 or later, Windows, installed (exe or MSI), 64-bit | Yes: notice + Update button; automatic with "Auto update" |
| 1.5.6 or later, Windows 32-bit (Sciter), installed | Only with "Auto update" on (otherwise notice + download page), from its own 32-bit installer, once a 32-bit build is published |
| Windows portable, Linux | Notice and download link only |
| Builds with a custom application name, or built with an empty `VEESTADESK_UPDATE_BASE_URL` | No check at all; the update settings are hidden |

## 8. Build-time switches

Read when the client is **compiled** (`hbb_common/src/branding.rs`); set to
the empty string to remove a default, leave unset to keep it.

| Variable | Default | Meaning |
| --- | --- | --- |
| `VEESTADESK_UPDATE_BASE_URL` | `http://vd.veesta.net:21114/updates` | base of the release tree; **empty = updates off** (no check, settings hidden) |
| `VEESTADESK_UPDATE_GITHUB_REPO` | none | `owner/name`: shorthand for the base `https://github.com/owner/name` (GitHub Releases have the same layout); overrides the base URL |
| `VEESTADESK_UPDATE_URL` | `<base>/latest.json` | explicit version-check URL (its answer must still point below the base) |
| `VEESTADESK_UPDATE_PUBLIC_KEY` | the company release key | base64 Ed25519 public key that must have signed the metadata |
| `VEESTADESK_UPDATE_KEY_ID` | `2026-ed25519-main` | key id that must appear in the signature file |

An invalid base URL (credentials, query, upper-case host, default port
written out, …) turns updates off instead of weakening the checks. An empty
or malformed public key or key id makes every signature check fail, so
nothing is ever installed.

## 9. Troubleshooting

| Symptom | Likely cause | What to do |
| --- | --- | --- |
| No notice appears | client is 1.5.5 or older; check turned off in Settings → General; the published version is not higher than the client's; port 21114 not reachable; Linux/portable users looking for an Update button | check `curl http://vd.veesta.net:21114/updates/latest.json` from the client's network; compare versions; upgrade 1.5.5 by hand |
| `curl` gives **404** for `latest.json` | nothing published yet, or published with `--keep-latest`, or `HBBS_EXTRA_ARGS` points `--updates-dir` elsewhere | `sudo publish-update.sh --list`; `--set-latest X.Y.Z`; check the configuration |
| `curl` cannot connect / times out | TCP 21114 closed in the firewall or provider security group; old server package without the listener; listener disabled with `--updates-dir none`; port taken by another program | open the port; upgrade the server; `grep 'update files' /var/log/veestadesk-server/hbbs.log` shows `serving ...`, `disabled` or `cannot listen` |
| Client log: `update artifact was not verified` | the metadata or signature is missing or invalid, the installer for this client type is not in the release, or a file's size/SHA-256 differs (corrupted or replaced) | re-publish the bundle made by `make-update-bundle.sh` with `--replace`; check that the needed installer (exe, msi or 32-bit) was in `artifacts/client/windows/` |
| `make-update-bundle.sh`: "does not verify with the public key compiled into the clients ... wrong secret key?" | the seed given is not the release key's secret half | use the right key; never change `branding.rs` to match a different key without a rotation (section 3) |
| `make-update-bundle.sh`: `VEESTADESK_UPDATE_ED25519_SEED is not set` | the variable was not exported for the command | put it in front of the command as in step d |
| `publish-update.sh` refuses: version already published | that version is on the server | use a new, higher version, or `--replace` if the files really must change |
| Notice appears but the install never starts | client is not installed (portable) or not on Windows; Auto update is off and nobody clicked Update | click Update; install the client properly |

See also [TROUBLESHOOTING.md](TROUBLESHOOTING.md).

## 10. Where the code is

| Part | Files |
| --- | --- |
| Defaults and build variables | `hbb_common/src/branding.rs` |
| Version check, release-tree rules | `veestadesk/src/common.rs` (`UpdateReleaseBase`, `is_update_check_available`, `do_check_software_update`) |
| Download, choosing the installer, install | `veestadesk/src/updater.rs`, `veestadesk/src/updater/artifact.rs`, `veestadesk/src/updater/download.rs` |
| Signature and metadata checks | `veestadesk/src/update_metadata.rs` |
| Signing tool | `veestadesk/res/update/generate_update_metadata.py` |
| Server file service | `veestadesk-server/src/update_server.rs`, option `--updates-dir` in `src/main.rs`; README section "Client update files" |
| Server publishing | `veestadesk-server/deploy/linux/publish-update.sh`, `backup.sh --with-updates` |
| Release tooling | `scripts/release/set-version.sh`, `scripts/release/make-update-bundle.sh` |
| Tests | `scripts/test/update-e2e-test.sh` (results: `reports/TEST_REPORT.md`) |

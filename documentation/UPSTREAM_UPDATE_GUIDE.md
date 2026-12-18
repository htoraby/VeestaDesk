# Upstream Update Guide

How to move Veesta Desk to a new upstream release of the RustDesk client
(`rustdesk/rustdesk`), the RustDesk server (`rustdesk/rustdesk-server`) and
their shared library (`rustdesk/hbb_common`), including security-only
updates. The procedure is repeatable because the brand changes are produced
by rules (`scripts/branding/rebrand.py`) rather than by hand, and the few
hand-written changes are small and listed below.

## 1. How the repositories are set up

| Directory | Upstream (remote `upstream`) | Veesta branch | Base |
| --- | --- | --- | --- |
| `veestadesk/` | https://github.com/rustdesk/rustdesk.git | `veestadesk` | tag `1.5.5` (`c8fcee54…`) |
| `veestadesk-server/` | https://github.com/rustdesk/rustdesk-server.git | `veestadesk` | tag `1.1.16` (`73523b31…`) |
| `hbb_common/` | https://github.com/rustdesk/hbb_common | `veestadesk-client` | `4aa4ed26519b15ede45ca3fa5b955c687b4cd3ae` (pinned by client 1.5.5) |
| | | `veestadesk-server` | `83419b6549636ee39dacef7776c473f5802e08d6` (pinned by server 1.1.16) |

- Client and server each have one submodule, `libs/hbb_common`, whose
  `.gitmodules` URL is the relative `../hbb_common`. The superproject
  records the commit of the matching fork branch (client →
  `veestadesk-client`, server → `veestadesk-server`).
- Pins (tags, SHAs, toolchains) live in `scripts/env.sh`; the export of the
  three repositories into `sources/` is done by
  `scripts/release/export-sources.sh` and restored by
  `scripts/setup/fetch-sources.sh`.
- Current Veesta commits:

  | Repository / branch | Commits (oldest first) |
  | --- | --- |
  | `veestadesk` / `veestadesk` (9 on 1.5.5) | `d6bf84cc9` configure fork (NOTICE, submodule URL) · `d4c87362d` branding architecture · `ec9fd3f4e` Rust core rename · `c360b4f83` user interface · `330523764` platform integrations · `bdc258a59` no upstream services, fail-closed updates · `12eb05437` build, packaging, artwork · `045205352` Flutter tests · `3caba3ad9` README |
  | `veestadesk-server` / `veestadesk` (5 on 1.1.16) | `7db28c0` configure fork · `97f6192` use the hbb_common fork · `178a03e` rename server binaries · `0e8cabf` packaging and Linux deployment scripts · `d2339bf` README |
  | `hbb_common` / `veestadesk-client` (5 on `4aa4ed2`) | `c332056` branding module, no upstream service defaults · `4f18781` veesta.com web pages · `e1e9151` branding self-test fix · `58f6f64` update settings documented · `7636ef1` company server compiled in as default, `www.veesta.com`, `ID_SERVER_2/_3`, `<id>@vd` alias |
  | `hbb_common` / `veestadesk-server` (6 on `83419b6`) | `3ecd744` branding module · `95784e2` veesta.com web pages · `6b6557d` two product strings that only exist in this older library revision · `2b45e8f` branding self-test fix · `11d4543` update settings documented · `101750d` company server default, `www.veesta.com` |

  The client and server changes of 2026-12-18 (built-in server alias,
  account pages, About page, placeholder icon, server Change ID) and of
  2026-12-19 (built-in server by name `vd.veesta.net`, no "set up your own
  server" text in the legacy UI) were still uncommitted in `veestadesk/`,
  `veestadesk-server/` and `hbb_common/` when this table was updated; add
  their commits here once made.

  Self-update from the company server (2026-12-19) added: client
  `0e3696910` self-update from the company's own release tree ·
  `ee012b11a` version 1.5.6; server `5680ddc` serve client update files,
  `publish-update.sh`; `hbb_common` / `veestadesk-client` `0a59793` update
  base URL and release key defaults · `2e7cc78` docs; `hbb_common` /
  `veestadesk-server` `cde5fe4` · `43f9a99` (the same two changes). Check
  `git log` in each repository for the authoritative list.

  **Product version vs. upstream base.** The client's product version is
  **1.5.6** (set with `scripts/release/set-version.sh`); the code is still
  based on upstream **1.5.5** (`UPSTREAM_CLIENT_TAG`, untouched by
  `set-version.sh`). After merging a new upstream release, set a product
  version **higher than every version already shipped**, or installed
  clients will not be offered the update (they never downgrade).

Throughout, `$WS` is the workspace root and `$OLD`/`$NEW` are tags:

```bash
WS=/home/user/VeestaDesk
source "$WS/scripts/env.sh"
```

## 2. Step 1 — fetch and choose the release

```bash
for r in veestadesk veestadesk-server hbb_common; do git -C "$WS/$r" fetch upstream --tags; done
git -C "$WS/veestadesk"        tag --sort=-creatordate | head      # newest client tags
git -C "$WS/veestadesk-server" tag --sort=-creatordate | head      # newest server tags
```

Use release tags only (not `nightly`, not `master`) unless a security fix
forces a specific commit (section 8). Read what changed:

```bash
OLD=1.5.5; NEW=<new client tag>
git -C "$WS/veestadesk" log --oneline "$OLD..$NEW"
git -C "$WS/veestadesk" diff --stat "$OLD" "$NEW" | tail -1
git -C "$WS/veestadesk" diff --name-only --diff-filter=A "$OLD" "$NEW" -- '*.png' '*.svg' '*.ico' '*.icns'   # new artwork
git -C "$WS/veestadesk" diff "$OLD" "$NEW" -- .github/workflows/flutter-build.yml .github/workflows/bridge.yml | grep -E 'RUST_VERSION|FLUTTER_VERSION|VCPKG_COMMIT_ID|flutter-version|_VERSION:'
```

Also read the GitHub release notes / changelog and any security advisories
for the range. For reference, the previous step 1.5.4 → 1.5.5 was 18 commits,
61 files changed, with the same hbb_common pin.

Before starting, make sure all three repositories are clean and exported:

```bash
for r in veestadesk veestadesk-server hbb_common; do git -C "$WS/$r" status --short; done
scripts/release/export-sources.sh
```

## 3. Step 2 — rebase the hbb_common fork

```bash
cd "$WS/veestadesk"
OLD_HBB=$(git ls-tree "$OLD" libs/hbb_common | awk '{print $3}')
NEW_HBB=$(git ls-tree "$NEW" libs/hbb_common | awk '{print $3}')
echo "$OLD_HBB -> $NEW_HBB"
```

If the two are equal, nothing changes in the fork for this side; skip to
step 3. Otherwise:

```bash
cd "$WS/hbb_common"
git fetch upstream                                   # makes $NEW_HBB available
git log --oneline "$OLD_HBB..$NEW_HBB"               # upstream changes in the library
git branch "veestadesk-client-before-$NEW" veestadesk-client    # safety copy
git rebase --onto "$NEW_HBB" "$OLD_HBB" veestadesk-client
```

Conflicts are normally confined to `src/config.rs` and `src/lib.rs` (the
places where `APP_NAME`, `ORG`, `RENDEZVOUS_SERVERS`, `RS_PUB_KEY`,
`get_rendezvous_server()`, `version_check_request()` and the help links are
wired to `branding.rs`). `src/branding.rs` is Veesta-only and also holds
the self-update defaults (`DEFAULT_UPDATE_BASE_URL`,
`DEFAULT_UPDATE_PUBLIC_KEY`, `DEFAULT_UPDATE_KEY_ID`, `update_check_url()`);
it never conflicts, but keep it. Rules when resolving:

- keep upstream's code; re-apply only the Veesta wiring to `crate::branding`
  (`RENDEZVOUS_SERVERS` = `branding::DEFAULT_ID_SERVERS`, `RS_PUB_KEY` =
  `branding::SERVER_PUBLIC_KEY`);
- if upstream adds a new public host, key or `rustdesk.com` URL, route it
  through `branding.rs` (no upstream service may become a default again; the
  only compiled-in service is the company server in `branding::DEFAULT_*`);
- if upstream adds product strings to the library, use
  `branding::APP_DISPLAY_NAME`;
- do not touch the protocol (`protos/`), key handling or cryptography.

Then test the module and grep for leftovers (the hbb_common fork is not
processed by `rebrand.py`; it is checked by the audit with
`scripts/branding/allowlist.py`):

```bash
cd "$WS/veestadesk"
git -C libs/hbb_common fetch "$WS/hbb_common" veestadesk-client && git -C libs/hbb_common checkout --detach FETCH_HEAD
cargo test -p hbb_common branding
git -C "$WS/hbb_common" grep -n -i -E 'rust[ _-]?desk\.com|rs-ny|RS_PUB_KEY = "[^"]' veestadesk-client -- src
```

> The tests `no_upstream_service_is_a_default` and
> `default_server_comes_with_its_key` guard the "no upstream service" rule
> and keep the company server and its key together. The upstream domain is spelled in pieces in the test
> (`["rust", "desk", ".com"].concat()`) so that brand-mapping tools never
> rewrite it — keep it that way when resolving conflicts.

Repeat for the server side with branch `veestadesk-server` and the server
tags (`git -C "$WS/veestadesk-server" ls-tree <tag> libs/hbb_common`). Commit
`6b6557d` only renames two product strings (crash-notice title and the
display-server override variable) that later moved out of the library
upstream; keep it while the new revision still contains them, drop it
otherwise. (A trial against `69cea8d`, the pin on server `master`, applies it
cleanly.)

## 4. Step 3 — merge the new release into the product branch

### 4.1 Merge

```bash
cd "$WS/veestadesk"
git checkout veestadesk
git merge --no-ff "$NEW" -m "Merge upstream $NEW"
git status --short | grep -E '^(UU|AA|DU|UD|AU|UA)'      # conflicted files
```

A merge keeps the Veesta commits intact and makes the next update easier.
Rebasing the short commit series (`git rebase --onto "$NEW" "$OLD" veestadesk`)
is an alternative when a linear history is wanted; the conflict rules are the
same.

### 4.2 Conflicts that are only mechanical renames

Most conflicts are lines where upstream changed something that Veesta only
renamed. Take the upstream side and let the tool rebrand it again
(in a merge, `--theirs` is the upstream tag):

```bash
git checkout --theirs -- <file> ...
git add <file> ...
```

`Cargo.lock` and `flutter/pubspec.lock` are always taken from upstream and
refreshed in 4.5. For modify/delete conflicts on upstream artwork or store
screenshots that Veesta deleted, keep them deleted (`git rm <file>`).

### 4.3 Files with hand-written changes — resolve manually

These carry logic, not just names; keep upstream's change **and** the Veesta
behaviour:

| Client file | Veesta change |
| --- | --- |
| `.gitmodules` | `url = ../hbb_common` |
| `src/common.rs` | API server has no upstream fallback, `is_public`, `is_api_server_configured()`; **self-update**: `UpdateReleaseBase` (release tree base, URL rules), `update_release_base()`, `is_update_check_available()`, `do_check_software_update()` as a plain `GET` of `<base>/latest.json` with no device data (upstream POSTs device information to its own API — do not bring that back) |
| `src/hbbs_http.rs`, `src/hbbs_http/http_client.rs`, `src/hbbs_http/downloader.rs` | HTTP client for update downloads below the release base (plain `http` allowed there) |
| `src/flutter_ffi.rs`, `src/flutter.rs` | FFI `main_get_app_display_name_sync`, `main_get_product_url`, `main_is_update_check_available`, `main_is_id_server_configured`; `is_disable_account` also true without an API server; display-name use |
| `src/client.rs`, `src/client/io_loop.rs` | clear error when no ID server is configured; `is_builtin_server_alias()`: `id@vd` (and upstream's `id@public`) means the build's own ID server |
| `src/rendezvous_mediator.rs` | idle (no registration) without a configured server; built-in relay only with the built-in ID server |
| `src/lang.rs`, `src/lang/*.rs`, `src/lang/template.rs` | five new keys: `derivative-notice`, `Source code`, `Open-source licenses`, `id-server-not-configured-error`, `server-not-configured-tip`; `id_input_tip` / `web_id_input_tip` say `<id>@vd` instead of `<id>@public` in the language files that translate them |
| `src/ui_interface.rs` | display name |
| `src/update_metadata.rs`, `src/update_metadata_tests.rs`, `src/updater.rs`, `src/updater/artifact.rs`, `src/updater/download.rs`, `src/update_hash.rs`, `src/manual_update.rs`, `src/update_metadata/*`, `res/update/*.py` (`generate_update_metadata.py`, `update_metadata_policy.py`, tests) | fail-closed updater: only the Veesta Desk release key from `branding.rs` is trusted, own signature context (`Veesta Desk update metadata v1`), release URLs must lie below the configured release base (company server by default, GitHub as a shorthand). Keep all of this when upstream changes its updater |
| `src/ui/index.tis` (update part) | upstream's download-and-run code in the legacy UI was **removed** (it was dead code); its update notice only opens the download page. Do not bring it back |
| `flutter/lib/common.dart` | `appDisplayName`, `productUrl()`, no-server status, update prompts only with an update service |
| `flutter/lib/desktop/pages/desktop_setting_page.dart`, `flutter/lib/mobile/pages/settings_page.dart` | About pages: "Source code" link only when `VEESTADESK_SOURCE_URL` is set; upstream's licence link and the attribution box are **removed** (owner's request, 2026-12-18) — when upstream changes these pages, do not bring them back |
| `flutter/lib/web/bridge.dart` | web stubs for the new FFI functions; product URLs (`https://www.veesta.com/...`) duplicated from `branding.rs` |
| `src/ui/index.tis` | legacy UI About text; status bar shows just "Ready" — upstream's `setup_server_tip` ("For faster connection, please set up your own server") is **removed** from `ConnectStatus` (owner's request, 2026-12-19). No UI may suggest setting up one's own server; when merging upstream, do not bring it back here or in the Flutter home page |
| `res/msi/preprocess.py`, `res/msi/Package/License.rtf` | manufacturer default, AGPL licence page |
| `README.md`, `NOTICE.md` | rewritten by hand |

| Server file | Veesta change |
| --- | --- |
| `.gitmodules` | `url = ../hbb_common` |
| `Cargo.toml` | package `veestadesk-server`, bins `veestadesk-hbbs/-hbbr/-utils`, `autobins = false`, licence/description |
| `src/common.rs` | `SERVER_AUTHOR` credit; version check only when `VEESTADESK_UPDATE_URL` is set |
| `src/update_server.rs`, `src/lib.rs`, `src/main.rs` (`--updates-dir`) | read-only HTTP listener for the client update files on TCP `PORT-2` (21114); Veesta-only, keep |
| `src/rendezvous_server.rs`, `src/peer.rs`, `src/database.rs` | Change ID: `handle_change_id` (TCP `RegisterPk`), `PeerMap::change_id`, `Database::change_id` |
| `src/main.rs`, `src/hbbr.rs`, `src/utils.rs` | names in help/version/log, `veestadesk-utils version` |
| `systemd/*`, `debian/*`, `rcd/*`, `deploy/linux/*` | new units and packaging (keep), add upstream packaging fixes by hand; `deploy/linux/publish-update.sh` and `backup.sh --with-updates` belong to the update service |
| `debian/changelog` | add a new Veesta entry on top of upstream's |
| `README.md`, `NOTICE.md` | rewritten by hand |

To see exactly what Veesta changed in a file:

```bash
git diff "$OLD" ORIG_HEAD -- src/rendezvous_mediator.rs        # Veesta delta (ORIG_HEAD = branch before the merge)
git log --oneline "$OLD..ORIG_HEAD" -- src/rendezvous_mediator.rs
```

### 4.4 Re-run the rebranding

When no conflict is left (and before committing the merge):

```bash
cd "$WS"
scripts/branding/rebrand.py --project client                 # dry run: what upstream brought in
scripts/branding/rebrand.py --project client --apply
scripts/branding/rebrand.py --project server --apply
git -C veestadesk status --short
```

The tool is idempotent — on the current trees a dry run reports
`files changed: 0   renames: 0` — so it only rewrites text that is new
upstream, renames new upstream files (`git mv`) and maps new MSI component
GUIDs (updating `scripts/branding/msi-guid-map.json`). Review the diff:
anything it renamed that is actually a wire, third-party or upstream name
must be protected in `rules.py` instead (see 5).

### 4.5 Submodule pointer and lock files

```bash
cd "$WS/veestadesk"
git -C libs/hbb_common fetch "$WS/hbb_common" veestadesk-client
git -C libs/hbb_common checkout --detach FETCH_HEAD
git add libs/hbb_common
git diff --cached --submodule=short -- libs/hbb_common

cargo update --workspace --offline          # refreshes the veestadesk package entries in Cargo.lock
(cd libs/portable && cargo update --workspace --offline)
git add Cargo.lock libs/portable/Cargo.lock
```

`--offline` works when every crate is already in the local cargo cache; if
upstream added dependencies, run `cargo fetch` first (or drop `--offline`).
For the server use the server toolchain:

```bash
cd "$WS/veestadesk-server"
git -C libs/hbb_common fetch "$WS/hbb_common" veestadesk-server
git -C libs/hbb_common checkout --detach FETCH_HEAD && git add libs/hbb_common
cargo "+$SERVER_RUST_VERSION" update --workspace --offline
git add Cargo.lock
```

Then commit the merge (`git commit`) in each repository.

## 5. Step 4 — artwork and branding audit

If step 1 listed new image files, decide for each whether it is product
artwork. If so, add it to `client_assets()` / `server_assets()` in
`scripts/branding/generate-assets.py` and regenerate (the audit's artwork
check only covers files listed in `branding/templates/asset-manifest.tsv`):

```bash
scripts/branding/generate-assets.py
```

Run the audit; it must report **zero unexplained references**:

```bash
scripts/test/branding-audit.py
```

For each unexplained hit choose exactly one:

| The hit is … | Do this |
| --- | --- |
| product branding the rules missed | improve `rules.py` (or add a per-file override in `rebrand.py`) and re-run `rebrand.py --apply` |
| a wire/protocol value, third-party name, upstream URL, or legal text | add a pattern to `rules.PROTECTED` with its category (4–7) and reason |
| a single deliberate exception | add an entry to `scripts/branding/allowlist.py` with category and reason |

## 6. Step 5 — pins, builds, tests, packages, export

1. Update `scripts/env.sh`: `UPSTREAM_CLIENT_TAG/SHA`, `UPSTREAM_SERVER_TAG/SHA`,
   `UPSTREAM_HBB_COMMON_CLIENT_SHA/SERVER_SHA`, and the toolchain pins taken
   from the new upstream workflows (`RUST_VERSION` in `flutter-build.yml`,
   `toolchain` in the server `build.yaml`, `FLUTTER_VERSION`, bridge
   `flutter-version`, `FLUTTER_RUST_BRIDGE_VERSION`, `CARGO_EXPAND_VERSION`,
   `VCPKG_COMMIT_ID`). Also update the hard-coded tags in
   `scripts/test/branding-audit.py` (`targets`: `"1.5.5"`, `"1.1.16"`) and
   the bases mentioned in `NOTICE.md` and the READMEs. Then raise the
   product version with `scripts/release/set-version.sh X.Y.Z` (see above),
   and update `TARBALL_NAME` in `scripts/release/server-upgrade.sh` if the
   server version changed.
2. If toolchains changed: `scripts/setup/install-rust.sh`,
   `scripts/setup/install-flutter.sh`, `scripts/setup/prepare-vcpkg.sh`.
3. Build:

   ```bash
   scripts/build/build-server.sh
   scripts/build/generate-bridge.sh
   scripts/build/build-client-linux.sh
   ```

4. Test:

   ```bash
   scripts/test/run-server-tests.sh
   sudo scripts/test/integration-test.sh
   scripts/test/branding-audit.py --artifacts artifacts
   ```

5. Package (`scripts/release/package-server.sh`, client `.deb` from
   `build-client-linux.sh`), record checksums.
6. Update `NOTICE.md` (upstream base), `reports/PROJECT_STATUS.md`, and export:

   ```bash
   scripts/release/export-sources.sh
   ```

## 7. Checklist

- [ ] All three repositories clean and exported before starting
- [ ] `git fetch upstream --tags` in all three; new tags chosen; changelog and advisories read
- [ ] Old/new hbb_common pins determined with `git ls-tree <tag> libs/hbb_common`
- [ ] Fork branch(es) rebased with `git rebase --onto`; no upstream host/key reintroduced
- [ ] `cargo test -p hbb_common branding` passes
- [ ] New tag merged into `veestadesk` (client and server)
- [ ] Mechanical conflicts: upstream side taken; hand-written files merged manually (4.3)
- [ ] `rebrand.py --project client|server --apply` run; diff reviewed
- [ ] Submodule pointers set to the rebased fork commits
- [ ] `cargo update --workspace` run; lock files committed
- [ ] New artwork added to the generator and regenerated
- [ ] `branding-audit.py` reports 0 unexplained
- [ ] `scripts/env.sh`, audit tags, NOTICE/README bases updated
- [ ] Server and client builds OK
- [ ] `run-server-tests.sh` and `integration-test.sh` all pass
- [ ] Artifact audit passes; packages and checksums produced
- [ ] `export-sources.sh` run; PROJECT_STATUS updated

## 8. Security-only updates

When upstream publishes a fix that is not yet in a release:

- Prefer waiting for the release tag if it is imminent.
- Otherwise cherry-pick the fix commits onto `veestadesk`
  (`git cherry-pick -x <sha>`), run `rebrand.py --apply` on the result,
  and record the extra commits in `NOTICE.md` and the release notes. If a fix
  touches hbb_common, cherry-pick it onto the fork branch and move the
  submodule pointer as in 4.5.
- Run the full step 4–5 sequence; the audit and both test scripts must pass.

## 9. Currently known upstream delta

### Server: 27 unreleased commits after 1.1.16

`git -C veestadesk-server log --oneline 1.1.16..upstream/master` lists 27
commits (newest 2026-12-05), including security hardening: rustls 0.23.48
and replacement of the reqwest fork for security advisories (#761), stripping
controller-supplied permissions from relay requests (#756), bounded message
sizes (#747), bounded console writes (#746, #717), bounded stalled relay
writes (#723), bounded WebSocket handshakes (#722), relay waiter expiration
after ID reuse (#721), relay UUID validation, key file permissions (#705),
punch request bounds (#713), UDP reflection/amplification fixes, protobuf
3.7.2 (#684). The full list is in `reports/SOURCE_ANALYSIS.md` §2. They
change 19 files (+4311/−608) and move the server's hbb_common pin from
`83419b6` to `69cea8d`.

A read-only trial merge (`git merge-tree --write-tree --name-only veestadesk upstream/master`)
predicts conflicts in `Cargo.lock`, `Cargo.toml`, `README.md`,
`debian/changelog`, `src/main.rs` and the `libs/hbb_common` submodule;
`src/common.rs`, `src/hbbr.rs`, `.github/workflows/build.yaml` and
`ui/setup.nsi` merge automatically. Rebasing the server fork branch onto
`69cea8d` conflicts in `src/config.rs` only (first commit); `6b6557d` applies
cleanly. Note that Veesta's systemd unit already sets `UMask=0077`, which
covers the key-file-permission issue (#705) for installations using those
units, but not other ways of running the binaries.

### Client: unreleased commits after 1.5.5

`upstream/master` was 55 commits ahead of 1.5.5 at the last fetch, with the
same hbb_common pin (`4aa4ed2`). A trial merge predicts conflicts in
`.github/workflows/flutter-build.yml`, `.github/workflows/playground.yml`,
`AGENTS.md`, `Cargo.lock`, `README.md`, `flutter/lib/utils/platform_channel.dart`
and `src/ui_cm_interface.rs`.

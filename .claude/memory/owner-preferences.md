# Owner preferences

Standing instructions from the repository owner. Each entry records what was
asked, when, and how it is being applied. Lines marked "Interpretation" are
the assistant's reading, not the owner's words.

## Delegate suitable work to Opus sub-sessions
- **Asked:** 2026-12-17, by the owner, during the first build session:
  "create sub session for the task and job or coding that you think Opus
  latest version can do that perfectly. so this will cause lower cost."
- **Why:** lower cost.
- **Scope:** all future work in this workspace.
- **Interpretation:** hand self-contained work with a clear brief
  (documentation, reports, diff reviews, CI workflow drafts, isolated coding)
  to a sub-agent running on the latest Opus model; keep work that depends on
  live build/test state, and project-wide decisions, in the main session;
  check what comes back before relying on it.

## Company domain is veesta.com
- **Asked:** 2026-12-17: "any site and domain with rustdesk like rustdesk.com
  will be as veesta.com".
- **Applied as:** every `rustdesk.com` host (including subdomains, paths and
  e-mail addresses outside authorship metadata) maps to the same host/path
  under `veesta.com` (`scripts/branding/rules.py`). Product web pages now
  default to `https://www.veesta.com/...` (see "Website is www.veesta.com").
- **Interpretation:** this covers upstream-owned web domains, not GitHub
  repository paths such as `github.com/rustdesk/...` or `rustdesk-org`
  (third-party dependencies that must keep working). It does not decide the
  service endpoints: the ID/relay server and key are compiled in per "Compile
  the company server in as the default" (host `vd.veesta.net`, under
  `veesta.net`); API server and update URL still have no default.

## Keep Claude-related material in `.claude/`
- **Asked:** 2026-12-17: "have .claude in repo root and then use from this dir
  as hidden for memory and other thing related to ... claude works".
- **Applied as:** project instructions in `.claude/CLAUDE.md`, memory notes in
  `.claude/memory/`. Nothing Claude-specific lives elsewhere in the repo.

## Compile the company server in as the default
- **Asked:** 2026-12-18, by the owner, after giving the server details
  (ID server `2.144.25.25:21116`, relay `2.144.25.25:21117`, public key
  `b5I8qg5T2rx64RjCTC1UKl2DN3gxIxDGg2k6K0arFis=`): "above settings can be
  include in code".
- **Changed 2026-12-19 to a host name:** the owner asked "can we use the
  domain against of ip? ... the new defaults are: ID Server:
  vd.veesta.net:21116 Relay Server: vd.veesta.net:21117". (The message used
  `vd.veesta.com` as an example; the stated values, `vd.veesta.net`, are what
  the build uses.) The public key is unchanged; the server machine is still
  the one at `2.144.25.25`.
- **Clarified intent, 2026-12-19:** "if them be blank internally use from
  defaults that I say and it should not visible to user. anyway the screen
  dialog will be open empty and when user place new IP so it will use".
- **Applied as:** `DEFAULT_ID_SERVER` = `vd.veesta.net:21116`,
  `DEFAULT_RELAY_SERVER` = `vd.veesta.net:21117` and
  `DEFAULT_SERVER_PUBLIC_KEY` in `hbb_common/src/branding.rs`. The defaults
  are **internal only**: used whenever the user's ID-server setting is empty,
  never shown in the UI and never written to the user's settings, so Settings
  → Network → ID/Relay server opens empty and "Export server config" exports
  nothing; a server the user enters wins; clearing it returns to the
  defaults. Each value can be replaced (or emptied) at build time with
  `VEESTADESK_ID_SERVER`, `VEESTADESK_RELAY_SERVER`,
  `VEESTADESK_SERVER_PUBLIC_KEY`. The API server still has no default; the
  client update tree has one since 2026-12-19 (see "Self-update is hosted on
  the owner's own server" below).
- **Interpretation:** "not visible" means not shown in the UI; the host name
  is still in the binary, logs and network traffic, so it is not secret. The
  key is a public key, so embedding it is safe; the server's private key must
  be backed up. The DNS A record `vd.veesta.net` → `2.144.25.25` was created
  by the owner on 2026-12-19 (other names under the domain go to a wildcard
  web host, `62.210.16.61`); with the name in place, moving the
  server needs only a DNS change. `vd.veesta.net` is outside `veesta.com`, so
  the client's `is_public()` check does not apply (it would for a
  `veesta.com` name). Documented in `documentation/CLIENT_CONFIGURATION.md`
  and `documentation/SERVER_INSTALLATION.md`.

## Website is www.veesta.com
- **Asked:** 2026-12-18: "in About, the web site is www.veesta.com not
  veesta.com".
- **Applied as:** product web pages default to `https://www.veesta.com`
  (website, `/docs/en`, `/docs/en/technical-support`, `/privacy.html`,
  `/download`) in `branding.rs` and `flutter/lib/web/bridge.dart`.
  `COMPANY_DOMAIN` stays `veesta.com`. Supersedes "product web pages default
  to `veesta.com`" in the veesta.com entry above.

## No RustDesk licence link or attribution box in About
- **Asked:** 2026-12-18: the owner asked to remove the "Open-source licenses:
  RustDesk (AGPL-3.0)" link and the blue attribution box from the About page.
- **Applied as:** removed from the desktop and mobile Flutter About pages. Do
  not re-add them (also not when merging upstream changes to those pages). A
  "Source code" link is shown only when `VEESTADESK_SOURCE_URL` is set. The
  licence and upstream attribution stay in `LICENCE` / `NOTICE.md` (shipped in
  the packages under `/usr/share/doc/veestadesk`), the MSI licence text and the
  source.
- **Interpretation:** AGPL-3.0 still requires offering the Corresponding Source
  and preserving legal notices; recommend setting `VEESTADESK_SOURCE_URL` for
  release builds and leave the legal assessment to the owner and counsel
  (`documentation/LICENSE_COMPLIANCE.md` §4).

## No "set up your own server" message
- **Asked:** 2026-12-19: "remove the message to user if he want to create its
  host server".
- **Applied as:** the legacy Sciter UI status bar shows just "Ready" (the
  `setup_server_tip` text "For faster connection, please set up your own
  server" was removed from `src/ui/index.tis` `ConnectStatus`); the Flutter UI
  had already dropped it. No UI text may suggest setting up one's own server;
  do not re-add it when merging upstream changes.

## Icon and logo: option A
- **Asked:** 2026-12-19: "the icon and logo, suggest to be view better, it is
  not ok".
- **Applied as:** the "V" cut out of a "D" design is rejected. Several design
  options were presented for the owner to choose from (`branding/options/`,
  contact sheet `reports/screenshots/icon-options.png`) rather than a single
  design; the chosen one is in the masters in `branding/icons/` and
  `branding/logos/`.
- **Chosen 2026-12-19:** asked which of the four proposals A–D to use, the
  owner answered "Keep A". A (white "VD" monogram on a blue → cyan tile) is
  the chosen design, in the masters and every build; B–D remain in
  `branding/options/` as alternatives. How to switch if the company later
  supplies official artwork: `documentation/BRANDING_GUIDE.md` §7.1.
- **Interpretation:** "Keep A" settles the choice among the proposals; it does
  not make A company-supplied artwork, so the company may still replace it.

## Self-update is hosted on the owner's own server
- **Asked:** 2026-12-19, when asked where Veesta Desk clients should download
  new versions from (GitHub Releases of the public repository was offered):
  "my own server as the server of ID/relay server information and ip and
  address. you can check the api also for the update".
- **Applied as:** the client release tree lives on the company server
  `vd.veesta.net` and is served read-only by `veestadesk-hbbs` on **TCP
  21114** (`http://vd.veesta.net:21114/updates`, `DEFAULT_UPDATE_BASE_URL` in
  `hbb_common/src/branding.rs`), not on GitHub Releases. Clients GET
  `<base>/latest.json` (no device data) and, on Windows, install only
  installers whose signed metadata verifies with the compiled-in release key.
  Release procedure and server side: `documentation/SELF_UPDATE.md`.
  GitHub Releases remain possible as a build-time alternative
  (`VEESTADESK_UPDATE_GITHUB_REPO`).
- **Interpretation:** "check the api also for the update" was read as "use the
  API port"; 21114 is the conventional (upstream) API port, and this server
  has no API, so the update files are served there. Plain HTTP is accepted
  because integrity comes from the signature; HTTPS can be added later.

## Update signing key: created by Claude, held by the owner
- **Asked:** 2026-12-19, when asked who should create the key that signs every
  update: "Claude creates it".
- **Applied as:** an Ed25519 release key was created in the session. Its
  **public** half (`DEFAULT_UPDATE_PUBLIC_KEY`) and key id
  (`DEFAULT_UPDATE_KEY_ID` = `2026-ed25519-main`) are in
  `hbb_common/src/branding.rs`. The **secret** half was given to the owner in
  the chat and is **not stored anywhere in the repository** (which is public).
- **Rules for future sessions:** never commit, log or write the secret key to
  any file. Sessions do not have it; when a release must be signed, ask the
  owner to provide it through the environment
  (`VEESTADESK_UPDATE_ED25519_SEED`, read by
  `scripts/release/make-update-bundle.sh`), or have the owner run that step.
  Losing it means installed clients can only be moved to a new key by hand;
  rotation procedure in `documentation/SELF_UPDATE.md` §3.

## Server access: scripts the owner runs, no credentials recorded
- **Asked:** 2026-12-19: the owner offered SSH access to the server
  (`vd.veesta.net`) so that Claude could update it with the latest release.
- **Applied as:** cloud sessions cannot open SSH connections (only HTTPS
  through the proxy), so server-side work is delivered as scripts the owner
  runs on the server: `scripts/release/server-upgrade.sh` (update or migrate
  the server, keeping its key pair) and
  `/opt/veestadesk-server/deploy/publish-update.sh` (publish client updates);
  steps in `documentation/SERVER_INSTALLATION.md` and
  `documentation/SELF_UPDATE.md`.
- **Rule:** do not record any credentials (user names with passwords,
  passwords, keys) in the repository, memory notes, reports or commit
  messages. If the owner sends credentials again, do not repeat them; suggest
  changing the password since it was shared in a chat.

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
  `VEESTADESK_SERVER_PUBLIC_KEY`. API server and update URL still have no
  default.
- **Interpretation:** "not visible" means not shown in the UI; the host name
  is still in the binary, logs and network traffic, so it is not secret. The
  key is a public key, so embedding it is safe; the server's private key must
  be backed up. The DNS A record `vd.veesta.net` → `2.144.25.25` must be
  created by the owner (on 2026-12-19 a wildcard sent every `veesta.net` /
  `veesta.com` name to `62.210.16.61`); with the name in place, moving the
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

## Icon and logo: offer options
- **Asked:** 2026-12-19: "the icon and logo, suggest to be view better, it is
  not ok".
- **Applied as:** the "V" cut out of a "D" design is rejected. Present several
  design options for the owner to choose from (`branding/options/`, contact
  sheet `reports/screenshots/icon-options.png`) rather than a single design;
  the chosen one replaces the masters in `branding/icons/` and
  `branding/logos/`.
- **State 2026-12-19:** four proposals A–D drawn; A (white "VD" monogram on a
  blue → cyan tile) is applied to the builds pending the owner's choice. How
  to switch: `documentation/BRANDING_GUIDE.md` §7.1.

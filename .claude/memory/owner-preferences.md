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
  under `veesta.com`; product web pages default to `veesta.com`
  (`libs/hbb_common/src/branding.rs`, `scripts/branding/rules.py`).
- **Interpretation:** this covers upstream-owned web domains, not GitHub
  repository paths such as `github.com/rustdesk/...` or `rustdesk-org`
  (third-party dependencies that must keep working). Service endpoints
  (ID/relay/API/update servers) still have no compiled-in default because a
  server is only usable together with its public key, which does not exist
  until the owner deploys one.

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
- **Applied as:** `DEFAULT_ID_SERVER`, `DEFAULT_RELAY_SERVER` and
  `DEFAULT_SERVER_PUBLIC_KEY` in `hbb_common/src/branding.rs` are the defaults
  used while Settings → Network is empty; user settings still win; each can be
  replaced (or emptied) at build time with `VEESTADESK_ID_SERVER`,
  `VEESTADESK_RELAY_SERVER`, `VEESTADESK_SERVER_PUBLIC_KEY`. API server and
  update URL still have no default. Supersedes the "no compiled-in service
  endpoint" note in the veesta.com entry above.
- **Interpretation:** the key is a public key, so embedding it is safe; the
  server's private key must be backed up, and moving to a DNS name later is
  advisable (documented in `documentation/CLIENT_CONFIGURATION.md`).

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

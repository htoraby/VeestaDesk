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

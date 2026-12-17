"""Explicit allowlist for the branding audit.

Each entry explains references to the original brand that are deliberately
kept and are not already covered by a protected pattern in rules.py.

    (project, path glob, line regex or None, category, reason)

project  "veestadesk", "veestadesk-server", "binary" (compiled artifacts) or "*"
category 4 protocol/compatibility, 5 third-party, 6 upstream reference,
         7 copyright/licensing/attribution
"""

ENTRIES = [
    # --- hbb_common fork (shared protocol / configuration library) ---------
    # The fork changes as little of the upstream library as possible so that
    # upstream fixes keep applying; only product identity and endpoints differ.
    ("*", "libs/hbb_common/src/config.rs", r'"rustdesk (docs|x11) [a-z0-9 -]+"', 4,
     "message-box help-link keys: wire identifiers sent by a peer and looked up locally (hbb_common HELPER_URL)"),
    ("*", "libs/hbb_common/protos/message.proto", r"^\s*//", 4,
     "comment in the protocol definition describing the upstream link-key convention"),
    ("*", "libs/hbb_common/Cargo.toml", r"^\s*#", 6,
     "comment in the hbb_common manifest about the upstream project's CI / dependency pinning"),
    ("*", "libs/hbb_common/src/*.rs", r"^\s*//", 6,
     "source comment in the shared hbb_common library describing upstream protocol behaviour (kept verbatim to keep the fork minimal)"),
    ("*", "libs/hbb_common/tests/*.rs", None, 6,
     "upstream integration-test fixtures of hbb_common (process-local names and payloads, never shown to users)"),
]

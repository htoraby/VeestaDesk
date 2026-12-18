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

    # --- compiled artifacts and package contents -----------------------------
    # `strings` shows fragments, so some protected values lose the context the
    # source-level patterns rely on. Each entry names the exact fragment.
    ("binary", "*", r"^rustdeskH3$", 4,
     "first eight bytes of the wire value `rustdesk_idd`, compiled as an inline comparison (src/virtual_display_manager.rs)"),
    ("binary", "*", r"virtual_display_manager::rustdesk_idd", 4,
     "Rust symbol path of the module `rustdesk_idd` (named after upstream's signed virtual display driver, a protected identifier) followed by a merged neighbouring byte (32-bit Windows build)"),
    ("binary", "*", r"rustdesk_iddamyuni_idd", 4,
     "the wire value `rustdesk_idd` (name of upstream's signed virtual display driver) merged by the linker with the neighbouring literal `amyuni_idd` (32-bit Windows build)"),
    ("binary", "*", r"upgrade_rustdesk|rustdesk docs ", 4,
     "fragment of a protected identifier split by string merging: the translation key of the upstream commercial server or a message-box help-link key"),
    ("binary", "*", r"^\s*RustDesk\)?\s*$", 7,
     "the upstream name on its own: the attribution constant (hbb_common::branding::UPSTREAM_NAME) and pieces of the localized derivative notice whose non-ASCII neighbours `strings` drops"),
    ("binary", "*", r"RUSTDESK_HWCODEC_|Testing decoder: ", 5,
     "environment variable of the third-party hardware-codec crate (rustdesk-org/hwcodec)"),
    ("binary", "*libdesktop_multi_window_plugin.so", None, 5,
     "log and symbol strings inside the third-party Flutter plugin rustdesk_desktop_multi_window"),
    ("binary", "*desktop_multi_window_plugin.dll", None, 5,
     "log, class and copyright strings inside the third-party Flutter plugin rustdesk_desktop_multi_window (Windows build)"),
    ("binary", "*printer_driver_adapter.dll", None, 5,
     "third-party printer driver adapter downloaded as a prebuilt upstream binary"),
    ("binary", "*", r"(?i)drivers[/\\]RustDeskPrinterDriver", 5,
     "files of the third-party printer driver package; their names are fixed by the driver's INF and catalogue"),
    ("binary", "*NOTICE.md", None, 7, "derivative-work notice shipped with the package (AGPL-3.0 attribution)"),
    ("binary", "*README.md", None, 7, "README of the release archive: states that the product is a modified version of the upstream project"),
    ("binary", "*BUILD-INFO.txt", None, 6, "build record naming the upstream release the binaries were built from"),
    ("binary", "*copyright", None, 7, "licence text"),
    ("binary", "*LICENSE", None, 7, "licence text"),
    ("binary", "*LICENCE", None, 7, "licence text"),
]

"""Branding rules shared by rebrand.py (apply) and branding-audit.py (verify).

Veesta Desk is a derivative of RustDesk. This module is the single place that
describes *how* the original brand is mapped and *which* original references
are deliberately kept. Nothing here performs a blind search-and-replace: every
occurrence of the original brand is classified first (see classify()).

Reference categories (project specification, section 6.3):
  1 user-facing branding            -> renamed
  2 internal product identifiers    -> renamed
  3 build / packaging identifiers   -> renamed
  4 protocol / compatibility ids    -> kept
  5 third-party dependencies        -> kept
  6 upstream repository references  -> kept
  7 copyright / licensing           -> kept
"""
import fnmatch
import re

# --------------------------------------------------------------------------
# Brand vocabulary
# --------------------------------------------------------------------------
# Company web domain. Every upstream web property (rustdesk.com and its
# subdomains) maps to the same host name under this domain, path unchanged:
#   https://rustdesk.com/privacy.html -> https://veesta.com/privacy.html
#   api.rustdesk.com                  -> api.veesta.com
DOMAIN = "veesta.com"
DOMAIN_LABEL = "veesta"

DISPLAY = "Veesta Desk"      # human readable
PASCAL = "VeestaDesk"        # PascalCase identifier (paths, services, registry)
CAMEL = "veestaDesk"         # camelCase identifier
LOWER = "veestadesk"         # executables, packages, lowercase identifiers
UPPER = "VEESTADESK"         # constants, environment variables
TITLE = "Veestadesk"         # generated identifiers such as VeestadeskImpl

# Any spelling of the original brand.
BRAND_RE = re.compile(r"rust[ _-]?desk", re.IGNORECASE)

# Former organisation / application identifiers that carry no "rustdesk" text.
ORG_REWRITES = [
    # (regex, replacement, note)
    (re.compile(r"com\.carriez\.flutter_hbb"), "com.veesta.veestadesk", "Android/Linux application id"),
    (re.compile(r"com\.(?:carriez|veesta)\.flutterHbb"), "com.veesta.veestadesk", "iOS/macOS bundle id (camel-case variant)"),
    (re.compile(r"com/carriez/flutter_hbb"), "com/veesta/veestadesk", "Android package path / JNI class path"),
    (re.compile(r"com_carriez_flutter_1hbb"), "com_veesta_veestadesk", "JNI symbol mangling of the Android package"),
    (re.compile(r"com\.carriez"), "com.veesta", "organisation qualifier"),
    (re.compile(r"com/carriez"), "com/veesta", "organisation path"),
    (re.compile(r"com_carriez"), "com_veesta", "organisation JNI prefix"),
]

# --------------------------------------------------------------------------
# Protected spans — text matched by these patterns is never rewritten.
# (category, reason, regex)
# --------------------------------------------------------------------------
_URL_TAIL = r"[^\s\"'<>)\]}`\\,;]*"
PROTECTED = [
    (6, "upstream GitHub repository / issue / release URL",
     re.compile(r"(?:https?://|git\+https://|git@)?(?:[\w.-]+\.)?github(?:usercontent)?\.com[/:]rustdesk(?:-org)?(?:/" + _URL_TAIL + r")?", re.I)),
    (6, "upstream-style release URL used as a URL-validation test fixture",
     re.compile(r"https?://(?:[\w.-]+@github\.com|github\.com:\d+|example\.com|github\.com/other|github\.com/rustdesk/other)/" + _URL_TAIL, re.I)),
    (6, "upstream container registry image",
     re.compile(r"ghcr\.io/rustdesk/" + _URL_TAIL, re.I)),
    (5, "third-party fork hosted by the rustdesk-org GitHub organisation",
     re.compile(r"rustdesk-org(?:/" + _URL_TAIL + r")?", re.I)),
    # Legal attribution: Veesta Desk must say that it is a modified version of
    # RustDesk (AGPL-3.0). These phrasings are how the product does that.
    (7, "legal attribution of the upstream project (AGPL-3.0 derivative notice)",
     re.compile(r"(?i:modified version of|modified derivative of|derivative of|based on|derived from|fork of|"
                r"upstream project|\u0627\u0632|\u0645\u0634\u0627\u0631\u06a9\u062a\u200c\u06a9\u0646\u0646\u062f\u06af\u0627\u0646) RustDesk(?: Server)?"
                r"|RustDesk(?: Server)? (?:contributors|project|authors|\(AGPL-3\.0\))"
                r"|RustDesk(?: Server)?: Copyright|UPSTREAM_NAME: &str = \"RustDesk\"")),
    (7, "authorship attribution of the upstream authors in crate metadata",
     re.compile(r"^authors\s*=\s*\[[^\]\n]*\]", re.I | re.M)),
    (6, "upstream GitHub repository named as owner/repo",
     re.compile(r"(?<![\w./-])rustdesk/(?:engine|rustdesk-server-pro|rustdesk-server|rustdesk|hbb_common)(?![\w-])")),
    (6, "upstream issue / pull-request shorthand",
     re.compile(r"(?:rustdesk/)?rustdesk(?:-server(?:-pro)?)?#\d+", re.I)),
    (6, "upstream commercial product name (RustDesk Server Pro) — not part of Veesta Desk",
     re.compile(r"RustDesk Server Pro|rustdesk-server-pro|rustdesk_server_pro", re.I)),
    (6, "upstream community / funding page",
     re.compile(r"(?:https?://)?(?:www\.)?(?:reddit\.com/r/rustdesk|ko-fi\.com/rustdesk|discord\.gg/\w+|twitter\.com/rustdesk|x\.com/rustdesk)" + _URL_TAIL, re.I)),
    (5, "third-party virtual display driver (rustdesk-org/RustDeskIddDriver): driver, device and INF names are fixed by the signed upstream binary",
     re.compile(r"RustDeskIddDriver|RustDeskIdd\b|RUSTDESK_IDD_DEVICE_STRING|IDD_IMPL_RUSTDESK|\brustdesk_idd\b|isRustDeskIdd|is_rustdesk_virtual_display")),
    (4, "peer protocol value: platform_additions key exchanged between peers",
     re.compile(r"kPlatformAdditionsRustDeskVirtualDisplays|RustDeskVirtualDisplays|rustdesk_virtual_displays")),
    (5, "third-party virtual display driver (rustdesk-org/RustDeskIddDriver): driver, device and INF names are fixed by the signed upstream binary",
     re.compile(r"RustDesk Idd Driver|RustDesk IDD\b")),
    (5, "third-party printer driver package (driver / INF / archive names fixed by the upstream binary)",
     re.compile(r"RustDeskPrinterDriver|RustDesk v4 Printer Driver|rustdesk_printer_driver_v4[-\w.]*")),
    (7, "copyright notice of the upstream authors",
     re.compile(r"The RustDesk Authors|Copyright[^\n]{0,40}RustDesk")),
    (5, "third-party privacy-mode helper (rustdesk-org/RustDeskTempTopMostWindow): window class is fixed by the injected DLL",
     re.compile(r"RustDeskTempTopMostWindow|RustDeskPrivacyWindowClass|RustDeskPrivacyWindow")),
    (4, "peer protocol value: Android storage-access path marker sent over the file-transfer channel",
     re.compile(r"/?@rustdesk/")),
    (5, "third-party Flutter plugin name",
     re.compile(r"rustdesk_desktop_multi_window")),
    (5, "branch name inside a third-party git dependency declaration",
     re.compile(r"branch\s*=\s*\"[^\"]*\"")),
]

# Multi-token identifiers that are replaced as a unit *before* the generic
# brand mapping (so that the organisation part is mapped as well).
PRE_REWRITES = [
    (re.compile(r"org\.rustdesk\.rustdesk"), "com.veesta.veestadesk", "D-Bus name / Flutter method-channel prefix"),
    (re.compile(r"com\.rustdesk(?=\.)"), "com.veesta", "reverse-DNS organisation qualifier"),
]

# --------------------------------------------------------------------------
# File classes
# --------------------------------------------------------------------------
# Files whose bare product name is prose shown to people.
HUMAN_GLOBS = [
    "src/lang/*.rs", "*.md", "*.txt", "*.rtf", "*.wxl", "*.html", "*.tis",
    "*.desktop", "*.service", "*.metainfo.xml", "*.arb", "fastlane/*",
    "*/strings.xml", "*.strings", "*.xib", "*.storyboard", "debian/control*",
    "debian/changelog", "debian/copyright",
]

# Files in which the bare product name is always prose, even when a
# grammatical suffix or hyphen is attached (RustDeski, RustDesk-Passwort).
ALWAYS_DISPLAY_GLOBS = ["src/lang/*.rs", "fastlane/*"]

BINARY_EXT = {
    ".png", ".ico", ".icns", ".jpg", ".jpeg", ".gif", ".bmp", ".webp", ".ttf",
    ".otf", ".woff", ".woff2", ".so", ".dll", ".dylib", ".a", ".lib", ".exe",
    ".jar", ".keystore", ".jks", ".p12", ".zip", ".gz", ".xz", ".bz2", ".7z",
    ".pdf", ".sqlite3", ".db", ".bin", ".dat", ".wasm", ".mp3", ".wav", ".ogg",
    ".car", ".nib", ".bundle",
}

IDENT_CH = re.compile(r"[A-Za-z0-9_]")
FILE_EXT_AFTER = re.compile(
    r"\.(?:exe|app|dmg|msi|msix|wxs|toml|lnk|plist|png|ico|icns|svg|desktop|json|inf|dll|zip|pkg|apk|aab|ipa|"
    r"deb|rpm|sh|bat|ps1|vbs|log|service|xcodeproj|xcworkspace|entitlements|AppImage|flatpak)\b")


def matches_any(path, globs):
    return any(fnmatch.fnmatch(path, g) or fnmatch.fnmatch(path, "*/" + g) for g in globs)


def is_human_file(path):
    return matches_any(path, HUMAN_GLOBS)


def protected_spans(text):
    """Return sorted [(start, end, category, reason)] of protected regions."""
    spans = []
    for cat, reason, rx in PROTECTED:
        for m in rx.finditer(text):
            if BRAND_RE.search(m.group(0)):
                spans.append((m.start(), m.end(), cat, reason))
    spans.sort()
    return spans


def _in_spans(spans, pos):
    for s, e, cat, reason in spans:
        if s <= pos < e:
            return (cat, reason)
        if s > pos:
            break
    return None


def classify(text, m, path, force=None):
    """Decide the replacement for one brand match.

    Returns (replacement, kind) where kind is one of
    'lower', 'upper', 'camel', 'title', 'ident', 'display'.
    `force` ('ident' | 'display') comes from a per-file override.
    """
    tok = m.group(0)
    before = text[m.start() - 1] if m.start() > 0 else ""
    after = text[m.end()] if m.end() < len(text) else ""
    rest = text[m.end():m.end() + 16]
    glued = bool(IDENT_CH.match(before or " ")) or bool(IDENT_CH.match(after or " "))

    if tok.lower() == "rustdesk" and text[m.end():m.end() + 4].lower() == ".com" \
            and not IDENT_CH.match(text[m.end() + 4:m.end() + 5] or " "):
        return DOMAIN_LABEL, "domain"   # rustdesk.com -> veesta.com (host, URL or e-mail)
    if tok == "rustdesk":
        return LOWER, "lower"
    if tok == "RUSTDESK":
        return UPPER, "upper"
    if tok == "rustDesk":
        return CAMEL, "camel"
    if tok == "Rustdesk":
        if glued:
            return TITLE, "title"
        return (PASCAL, "ident") if force == "ident" else (DISPLAY, "display")
    if tok == "RustDesk":
        if force == "ident":
            return PASCAL, "ident"
        if force == "display":
            return DISPLAY, "display"
        if matches_any(path, ALWAYS_DISPLAY_GLOBS):
            return DISPLAY, "display"
        if glued:
            return PASCAL, "ident"
        if FILE_EXT_AFTER.match(rest):
            return PASCAL, "ident"
        if before in "/\\" or after in "/\\":
            return PASCAL, "ident"
        if rest.startswith("://"):
            return PASCAL, "ident"      # pseudo URL scheme
        if before == "." and text[max(0, m.start() - 12):m.start()].count(".") >= 2:
            return PASCAL, "ident"      # reverse-DNS: com.example.RustDesk
        if is_human_file(path):
            return DISPLAY, "display"
        if after == "-" and IDENT_CH.match(text[m.end() + 1:m.end() + 2] or " ") and before != " ":
            return PASCAL, "ident"      # RustDesk-service, RustDesk-$uid
        if before in "\"'" and after == before:
            return PASCAL, "ident"      # the whole literal is the product id
        return DISPLAY, "display"
    # Spaced / underscored spellings.
    if tok in ("Rust Desk", "RUST DESK"):
        return (DISPLAY if tok[1] == "u" else DISPLAY.upper()), "display"
    if tok == "rust desk":
        return DISPLAY.lower(), "display"
    if tok == "Rust_Desk":
        return "Veesta_Desk", "ident"
    if tok.lower() == "rust_desk":
        return "veesta_desk", "lower"
    if tok.lower() == "rust-desk":
        return "veesta-desk", "lower"
    return LOWER if tok.islower() else PASCAL, "ident"


# In the self-update subsystem a GitHub *release* URL is not a reference to
# the upstream project: it is the product's own release location (and, in
# unit tests, a fixture for the URL policy). Those URLs are mapped like any
# other product identifier; the real location is supplied at build time
# (VEESTADESK_UPDATE_GITHUB_REPO) and is empty by default.
RELEASE_URL_RE = re.compile(r"/releases(?:/|$)|github\.com(?::\d+)?/(?:rustdesk|other)/(?:rustdesk|other)/?$", re.I)


def rewrite_text(text, path, overrides=(), map_release_urls=False):
    """Apply the brand mapping to `text`.

    Returns (new_text, changes, kept) where
      changes = [(lineno, old, new, kind)]
      kept    = [(lineno, token, category, reason)]
    """
    pre_changes = []
    for rx, repl, _note in PRE_REWRITES:
        text, n = rx.subn(repl, text)
        if n:
            pre_changes.append((0, rx.pattern, repl, "org"))
    spans = protected_spans(text)
    if map_release_urls:
        spans = [sp for sp in spans if not RELEASE_URL_RE.search(text[sp[0]:sp[1]])]
    line_starts = [0]
    for i, ch in enumerate(text):
        if ch == "\n":
            line_starts.append(i + 1)

    def lineno(pos):
        lo, hi = 0, len(line_starts) - 1
        while lo < hi:
            mid = (lo + hi + 1) // 2
            if line_starts[mid] <= pos:
                lo = mid
            else:
                hi = mid - 1
        return lo + 1

    def line_of(pos):
        n = lineno(pos)
        end = line_starts[n] - 1 if n < len(line_starts) else len(text)
        return text[line_starts[n - 1]:end]

    out, last, changes, kept = [], 0, list(pre_changes), []
    for m in BRAND_RE.finditer(text):
        prot = _in_spans(spans, m.start())
        if prot:
            kept.append((lineno(m.start()), m.group(0), prot[0], prot[1]))
            continue
        force = None
        if overrides:
            ln = line_of(m.start())
            for rx, kind in overrides:
                if rx.search(ln):
                    force = kind
                    break
        if force == "keep":
            kept.append((lineno(m.start()), m.group(0), 4, "explicit per-file retention (see rules)"))
            continue
        new, kind = classify(text, m, path, force)
        out.append(text[last:m.start()])
        out.append(new)
        last = m.end()
        changes.append((lineno(m.start()), m.group(0), new, kind))
    out.append(text[last:])
    new_text = "".join(out)
    for rx, repl, _note in ORG_REWRITES:
        new_text, n = rx.subn(repl, new_text)
        if n:
            changes.append((0, rx.pattern, repl, "org"))
    return new_text, changes, kept


def rewrite_path(path):
    """Brand mapping for a repository-relative path (file / directory names)."""
    for rx, repl, _note in PRE_REWRITES:
        path = rx.sub(repl, path)
    spans = protected_spans(path)
    out, last = [], 0
    for m in BRAND_RE.finditer(path):
        if _in_spans(spans, m.start()):
            continue
        tok = m.group(0)
        new = {"rustdesk": LOWER, "RUSTDESK": UPPER, "rustDesk": CAMEL, "Rustdesk": TITLE}.get(tok, PASCAL)
        out.append(path[last:m.start()])
        out.append(new)
        last = m.end()
    out.append(path[last:])
    new_path = "".join(out)
    new_path = new_path.replace("com/carriez/flutter_hbb", "com/veesta/veestadesk")
    return new_path

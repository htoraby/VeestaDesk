#!/usr/bin/env python3
"""Veesta Desk branding audit.

Searches the client, the server and the hbb_common fork for every remaining
spelling of the original brand (rustdesk, RustDesk, Rustdesk, "Rust Desk",
RUSTDESK, rust_desk, rust-desk, ...) and for the former organisation id
(com.carriez) in

  * the text of every tracked file,
  * file and directory names,
  * artwork (the brand images must differ from the upstream files),
  * compiled artifacts: strings of executables / shared libraries and the
    metadata and file list of .deb packages (optional, --artifacts).

Every hit must be explained by one of
  1. a protected pattern in scripts/branding/rules.py (third-party names,
     upstream repository URLs, protocol identifiers, legal attribution),
  2. a file the rebranding tool deliberately leaves alone (rebrand.py), or
  3. an entry of scripts/branding/allowlist.py.
Anything else is reported as UNEXPLAINED and makes the audit fail (exit 1).

    branding-audit.py [--artifacts DIR ...] [--report FILE] [--json FILE]
"""
import argparse
import collections
import datetime
import json
import os
import re
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
WS = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(WS, "scripts", "branding"))
import rules      # noqa: E402
import rebrand    # noqa: E402
import allowlist  # noqa: E402

ORG_RE = re.compile(r"carriez", re.I)
CATEGORY = {
    1: "user-facing branding", 2: "internal product identifier", 3: "build / packaging identifier",
    4: "protocol / compatibility identifier", 5: "third-party dependency",
    6: "upstream repository reference", 7: "copyright / licensing / attribution",
}


def git(root, *args):
    return subprocess.run(["git", "-C", root, *args], capture_output=True, check=True).stdout


def tracked(root):
    return [f for f in git(root, "ls-files", "-z").decode("utf-8", "surrogateescape").split("\0") if f]


def allow_reason(project, path, line):
    for proj, glob, rx, cat, reason in allowlist.ENTRIES:
        if proj not in (project, "*"):
            continue
        if not (rules.matches_any(path, [glob]) or path == glob):
            continue
        if rx is None or re.search(rx, line):
            return cat, reason
    return None


class Audit:
    def __init__(self):
        self.retained = collections.defaultdict(list)   # (project, cat, reason) -> [(path, line, token)]
        self.unexplained = []                           # (project, where, token, context)
        self.stats = collections.Counter()
        self.notes = []

    def keep(self, project, cat, reason, path, lineno, token):
        self.retained[(project, cat, reason)].append((path, lineno, token))
        self.stats[(project, "retained")] += 1

    def bad(self, project, where, token, context):
        self.unexplained.append((project, where, token, context.strip()[:160]))
        self.stats[(project, "unexplained")] += 1

    # -- source text ------------------------------------------------------
    def scan_sources(self, project, root, exclude, sub_prefix=""):
        for rel in tracked(root):
            full = os.path.join(root, rel)
            if os.path.islink(full) or not os.path.isfile(full):
                continue
            path = sub_prefix + rel
            self.stats[(project, "files")] += 1
            # file / directory names
            for m in list(rules.BRAND_RE.finditer(rel)) + list(ORG_RE.finditer(rel)):
                if rules.rewrite_path(rel) == rel and rules.protected_spans(rel):
                    span = rules.protected_spans(rel)[0]
                    self.keep(project, span[2], "file name: " + span[3], path, 0, m.group(0))
                else:
                    a = allow_reason(project, path, rel)
                    if a:
                        self.keep(project, a[0], "file name: " + a[1], path, 0, m.group(0))
                    else:
                        self.bad(project, f"{path} (file name)", m.group(0), rel)
            try:
                data = open(full, "rb").read()
            except OSError:
                continue
            if rebrand.is_binary(rel, data):
                continue
            text = data.decode("utf-8", "replace")
            if not rules.BRAND_RE.search(text) and not ORG_RE.search(text):
                continue
            excl = rebrand.excluded(rel, exclude) if not sub_prefix else None
            spans = rules.protected_spans(text)
            lines = text.split("\n")
            offs, pos = [], 0
            for ln in lines:
                offs.append(pos)
                pos += len(ln) + 1
            import bisect
            for m in list(rules.BRAND_RE.finditer(text)) + list(ORG_RE.finditer(text)):
                self.stats[(project, "occurrences")] += 1
                i = bisect.bisect_right(offs, m.start()) - 1
                line = lines[i]
                a = allow_reason(project, path, line)
                prot = rules._in_spans(spans, m.start())
                if excl:
                    cat = (7 if ("attribution" in excl or "licence" in excl or "copyright" in excl or "derivative" in excl)
                           else 5 if ("third-party" in excl or "generated" in excl or "Docker" in excl or "container" in excl)
                           else 6)
                    self.keep(project, cat,
                              "file not rewritten: " + excl, path, i + 1, m.group(0))
                elif prot:
                    self.keep(project, prot[0], prot[1], path, i + 1, m.group(0))
                elif a:
                    self.keep(project, a[0], a[1], path, i + 1, m.group(0))
                else:
                    self.bad(project, f"{path}:{i + 1}", m.group(0), line)

    # -- artwork ------------------------------------------------------------
    def scan_artwork(self, project, root, upstream_ref):
        manifest = os.path.join(WS, "branding", "templates", "asset-manifest.tsv")
        if not os.path.exists(manifest):
            self.notes.append("asset manifest missing: artwork not checked")
            return
        same = []
        n = 0
        for row in open(manifest).read().splitlines()[1:]:
            proj, rel = row.split("\t")[:2]
            if proj != project:
                continue
            n += 1
            try:
                up = git(root, "rev-parse", "-q", "--verify", f"{upstream_ref}:{rel}").strip()
            except subprocess.CalledProcessError:
                continue   # new path, no upstream artwork there
            cur = subprocess.run(["git", "-C", root, "hash-object", os.path.join(root, rel)],
                                 capture_output=True, text=True).stdout.strip().encode()
            if up == cur:
                same.append(rel)
        self.stats[(project, "artwork_checked")] = n
        for rel in same:
            self.bad(project, rel, "upstream artwork", "brand image is byte-identical to the upstream file")

    # -- compiled artifacts -------------------------------------------------
    def scan_binary(self, project, label, path):
        try:
            out = subprocess.run(["strings", "-n", "6", path], capture_output=True, check=True).stdout
            # Windows binaries keep much of their text as UTF-16.
            out += b"\n" + subprocess.run(["strings", "-el", "-n", "6", path], capture_output=True, check=True).stdout
        except (OSError, subprocess.CalledProcessError):
            return
        text = out.decode("utf-8", "replace")
        spans = rules.protected_spans(text)
        lines = text.split("\n")
        offs, pos = [], 0
        for ln in lines:
            offs.append(pos)
            pos += len(ln) + 1
        import bisect
        hits = 0
        for m in list(rules.BRAND_RE.finditer(text)) + list(ORG_RE.finditer(text)):
            hits += 1
            i = bisect.bisect_right(offs, m.start()) - 1
            line = lines[i]
            prot = rules._in_spans(spans, m.start())
            a = allow_reason("binary", label, line)
            if a:      # an explicit entry describes a binary string better than a generic pattern
                self.keep(project, a[0], "compiled binary: " + a[1], label, 0, m.group(0))
            elif prot:
                self.keep(project, prot[0], "compiled binary: " + prot[1], label, 0, m.group(0))
            elif a:
                self.keep(project, a[0], "compiled binary: " + a[1], label, 0, m.group(0))
            else:
                self.bad(project, f"{label} (binary string)", m.group(0), line)
        self.stats[(project, "binary_strings")] += hits
        self.stats[(project, "binaries")] += 1

    def scan_artifacts(self, directory):
        for dirpath, _dirs, files in os.walk(directory):
            for name in sorted(files):
                path = os.path.join(dirpath, name)
                rel = os.path.relpath(path, WS)
                project = "veestadesk-server" if "server" in rel else "veestadesk"
                if rules.BRAND_RE.search(name):
                    self.bad(project, rel, "artifact name", name)
                if name.endswith(".deb"):
                    self.scan_deb(project, rel, path)
                elif name.endswith(".rpm"):
                    self.scan_rpm(project, rel, path)
                elif name.endswith(".zip"):
                    with tempfile.TemporaryDirectory() as tmp:
                        subprocess.run(["unzip", "-q", path, "-d", tmp], check=False)
                        self.scan_tree(project, rel, tmp)
                elif name.endswith(".msi"):
                    self.notes.append(f"{rel}: MSI contents are not unpacked by the audit (same binaries as the portable zip)")
                elif name.endswith((".tar.gz", ".tgz")):
                    with tempfile.TemporaryDirectory() as tmp:
                        subprocess.run(["tar", "-xzf", path, "-C", tmp], check=False)
                        self.scan_tree(project, rel, tmp)
                elif self.is_elf(path):
                    self.scan_binary(project, rel, path)

    @staticmethod
    def is_elf(path):
        try:
            head = open(path, "rb").read(4)
            return head == b"\x7fELF" or head[:2] == b"MZ"     # ELF or Windows PE
        except OSError:
            return False

    def scan_tree(self, project, label, root):
        for dirpath, _dirs, files in os.walk(root):
            for name in files:
                p = os.path.join(dirpath, name)
                inner = os.path.relpath(p, root)
                if rules.BRAND_RE.search(inner):
                    a = allow_reason("binary", label, inner)
                    if a:
                        self.keep(project, a[0], "packaged file name: " + a[1], f"{label}!{inner}", 0, inner)
                    else:
                        self.bad(project, f"{label}!{inner}", "packaged file name", inner)
                if os.path.islink(p):
                    continue
                if self.is_elf(p):
                    self.scan_binary(project, f"{label}!{inner}", p)
                else:
                    try:
                        data = open(p, "rb").read()
                    except OSError:
                        continue
                    if b"\0" in data[:4096]:
                        continue
                    text = data.decode("utf-8", "replace")
                    spans = rules.protected_spans(text)
                    for m in rules.BRAND_RE.finditer(text):
                        ls = text.rfind("\n", 0, m.start()) + 1
                        le = text.find("\n", m.start())
                        line = text[ls:le if le >= 0 else len(text)]
                        prot = rules._in_spans(spans, m.start())
                        a = allow_reason("binary", f"{label}!{inner}", line)
                        if prot:
                            self.keep(project, prot[0], "packaged file: " + prot[1], f"{label}!{inner}", 0, m.group(0))
                        elif a:
                            self.keep(project, a[0], "packaged file: " + a[1], f"{label}!{inner}", 0, m.group(0))
                        else:
                            self.bad(project, f"{label}!{inner}", m.group(0), line)

    def scan_rpm(self, project, label, path):
        import shutil
        if not (shutil.which("rpm2cpio") and shutil.which("cpio")):
            self.notes.append(f"{label}: rpm2cpio/cpio not available, package contents not scanned")
            return
        info = subprocess.run(["rpm", "-qpi", path], capture_output=True, text=True).stdout
        for m in rules.BRAND_RE.finditer(info):
            ls = info.rfind("\n", 0, m.start()) + 1
            self.bad(project, f"{label} (package metadata)", m.group(0), info[ls:info.find("\n", m.start())])
        with tempfile.TemporaryDirectory() as tmp:
            subprocess.run(f"rpm2cpio '{path}' | cpio -idm --quiet", shell=True, cwd=tmp, check=False,
                           stderr=subprocess.DEVNULL)
            self.scan_tree(project, label, tmp)
        self.stats[(project, "packages")] += 1

    def scan_deb(self, project, label, path):
        info = subprocess.run(["dpkg-deb", "-I", path], capture_output=True, text=True).stdout
        for m in rules.BRAND_RE.finditer(info):
            ls = info.rfind("\n", 0, m.start()) + 1
            self.bad(project, f"{label} (package metadata)", m.group(0), info[ls:info.find("\n", m.start())])
        with tempfile.TemporaryDirectory() as tmp:
            subprocess.run(["dpkg-deb", "-R", path, tmp], check=False)
            self.scan_tree(project, label, tmp)
        self.stats[(project, "packages")] += 1


def render(audit, targets, artifact_dirs):
    now = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%d %H:%M UTC")
    out = []
    w = out.append
    total_bad = len(audit.unexplained)
    w("# Branding Audit")
    w("")
    w(f"Generated by `scripts/test/branding-audit.py` on {now}. Do not edit by hand; re-run the script.")
    w("")
    w(f"**Result: {'PASS — no unexplained reference to the original brand' if total_bad == 0 else f'FAIL — {total_bad} unexplained reference(s)'}**")
    w("")
    w("The audit looks for every spelling of the original brand (`rustdesk`, `RustDesk`, `Rustdesk`, `Rust Desk`, "
      "`rust desk`, `RUSTDESK`, `RUST DESK`, `rust_desk`, `rust-desk`) and for the former organisation identifier "
      "(`carriez`) in file contents, file names, artwork and — when artifacts are given — in compiled binaries and "
      "packages. A reference is *retained* only when a rule explains it; everything else is *unexplained*.")
    w("")
    w("## Summary")
    w("")
    w("| Project | Tracked files | Brand occurrences found | Retained (explained) | Unexplained |")
    w("| --- | ---: | ---: | ---: | ---: |")
    for name, _root, _ref in targets:
        s = audit.stats
        w(f"| {name} | {s[(name, 'files')]} | {s[(name, 'occurrences')]} | {s[(name, 'retained')]} | {s[(name, 'unexplained')]} |")
    w("")
    w("Artwork: " + ", ".join(f"{n}: {audit.stats[(n, 'artwork_checked')]} brand images verified to differ from upstream"
                              for n, _r, _f in targets if audit.stats[(n, 'artwork_checked')]) + ".")
    if artifact_dirs:
        w("")
        w("Compiled artifacts scanned: " + ", ".join(
            f"{n}: {audit.stats[(n, 'binaries')]} binaries ({audit.stats[(n, 'binary_strings')]} brand strings, all classified), "
            f"{audit.stats[(n, 'packages')]} package(s)" for n, _r, _f in targets) + ".")
    for note in audit.notes:
        w("")
        w(f"Note: {note}")
    w("")
    w("## Unexplained references")
    w("")
    if not audit.unexplained:
        w("None.")
    else:
        w("| Project | Location | Token | Context |")
        w("| --- | --- | --- | --- |")
        for proj, where, tok, ctx in audit.unexplained[:400]:
            w(f"| {proj} | `{where}` | `{tok}` | `{ctx.replace('|', '¦').replace('`', chr(39))}` |")
        if len(audit.unexplained) > 400:
            w(f"| … | {len(audit.unexplained) - 400} more | | |")
    w("")
    w("## Intentionally retained references")
    w("")
    w("Each row is one reason; the count is the number of occurrences it explains. Categories follow the project "
      "specification: 4 protocol/compatibility, 5 third-party dependency, 6 upstream repository reference, "
      "7 copyright/licensing/attribution.")
    for name, _root, _ref in targets:
        rows = [(k, v) for k, v in audit.retained.items() if k[0] == name]
        if not rows:
            continue
        w("")
        w(f"### {name}")
        w("")
        w("| Category | Reason | Occurrences | Files | Example |")
        w("| --- | --- | ---: | ---: | --- |")
        for (proj, cat, reason), items in sorted(rows, key=lambda kv: (kv[0][1], -len(kv[1]))):
            files = sorted({p for p, _l, _t in items})
            p, ln, tok = items[0]
            ex = f"`{p}{':' + str(ln) if ln else ''}` (`{tok}`)"
            w(f"| {cat} {CATEGORY.get(cat, '')} | {reason} | {len(items)} | {len(files)} | {ex} |")
    w("")
    w("## How to use")
    w("")
    w("```bash")
    w("scripts/test/branding-audit.py                       # sources only")
    w("scripts/test/branding-audit.py --artifacts artifacts # sources + built binaries and packages")
    w("```")
    w("")
    w("The exit status is 0 when there is no unexplained reference and 1 otherwise, so the audit can gate a "
      "release and must be re-run after every upstream merge (see `documentation/UPSTREAM_UPDATE_GUIDE.md`). "
      "To retain a new reference deliberately, add a protected pattern to `scripts/branding/rules.py` or an "
      "entry with a reason to `scripts/branding/allowlist.py`.")
    return "\n".join(out) + "\n"


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--artifacts", action="append", default=[], help="directory with built artifacts to scan")
    ap.add_argument("--report", default=os.path.join(WS, "reports", "BRANDING_AUDIT.md"))
    ap.add_argument("--json", default=os.path.join(WS, "reports", "branding-audit.json"))
    ap.add_argument("--no-report", action="store_true")
    args = ap.parse_args()

    targets = [
        ("veestadesk", os.path.join(WS, "veestadesk"), "1.5.5"),
        ("veestadesk-server", os.path.join(WS, "veestadesk-server"), "1.1.16"),
    ]
    audit = Audit()
    for name, root, ref in targets:
        if not os.path.isdir(root):
            audit.notes.append(f"{name}: source tree not found")
            continue
        key = "client" if name == "veestadesk" else "server"
        audit.scan_sources(name, root, rebrand.PROJECTS[key]["exclude"])
        sub = os.path.join(root, "libs", "hbb_common")
        if os.path.exists(os.path.join(sub, ".git")):
            audit.scan_sources(name, sub, {}, sub_prefix="libs/hbb_common/")
        audit.scan_artwork(name, root, ref)
    for d in args.artifacts:
        d = os.path.join(WS, d) if not os.path.isabs(d) else d
        if os.path.isdir(d):
            audit.scan_artifacts(d)

    report = render(audit, targets, args.artifacts)
    if not args.no_report:
        os.makedirs(os.path.dirname(args.report), exist_ok=True)
        open(args.report, "w").write(report)
        detail = {
            "unexplained": [dict(project=p, where=w_, token=t, context=c) for p, w_, t, c in audit.unexplained],
            "retained": [dict(project=k[0], category=k[1], reason=k[2], count=len(v),
                              locations=[f"{p}:{l}" if l else p for p, l, _t in v][:2000]) for k, v in audit.retained.items()],
        }
        json.dump(detail, open(args.json, "w"), indent=1, sort_keys=True)
    for name, _r, _f in targets:
        s = audit.stats
        print(f"{name}: files={s[(name, 'files')]} occurrences={s[(name, 'occurrences')]} "
              f"retained={s[(name, 'retained')]} unexplained={s[(name, 'unexplained')]}")
    print("PASS" if not audit.unexplained else f"FAIL: {len(audit.unexplained)} unexplained reference(s)")
    sys.exit(0 if not audit.unexplained else 1)


if __name__ == "__main__":
    main()

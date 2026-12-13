#!/usr/bin/env python3
"""Checks the project without Xcode or a Swift compiler.

What it checks:
  1. project.pbxproj is consistent (unique ids, every reference exists, files exist on disk).
  2. Every Swift file in VBCStainachDamen/ and VBCStainachWidget/ is compiled by a target.
  3. Swift syntax of every file (tree-sitter-swift; no type checking).
  4. No type name is declared twice inside one target (the widget and the app are separate modules).
  5. Files that only the app compiles are not used by the widget extension (by type name).
  6. No secrets and no unknown network hosts in the source (rules: no private tokens, no invented endpoints).
  7. References between files: "Type.member" must exist, and calls of the project's own functions and initialisers
     must use argument labels that fit a declaration (tools/check_references.py).

What it cannot check: types of expressions, optionals, protocol conformance, generic constraints. Only the Xcode
build does that.

Usage (from the repository root):  python3 -I tools/check_project.py
Exit code 0 = everything fine, 1 = errors found (warnings do not change the exit code).
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))

PBX = ROOT / "VBCStainachDamen.xcodeproj" / "project.pbxproj"
ID_RE = re.compile(r"[0-9A-F]{24}")
APP_PHASE = "000000000000000000000013"
WIDGET_PHASE = "000000000000000000000014"
MAIN_GROUP = "00000000000000000000000F"

# Hosts that may appear in the source. Everything else is reported.
ALLOWED_HOSTS = {
    "www.volleynet.at": "öffentliche Seiten des ÖVV (Abruf per GET, geklärt: Freigabe offen)",
    "volleynet.at": "öffentliche Seiten des ÖVV",
    "api.volleynet.cc": "Live-Ticker: nur Test auf Freigabe in LiveTickerProbeClient (liefert 401, nicht umgehen)",
    "score.volleystation.com": "VolleyStation: nur Partner, nicht integriert",
    "www.apple.com": "Apple-Dokumentation in Kommentaren",
    "developer.apple.com": "Apple-Dokumentation in Kommentaren",
    "example.com": "Platzhalter",
    "www.w3.org": "XML-Namespace",
}
SECRET_RE = re.compile(
    r"""(?ix)(api[_-]?key|secret|passwort|password|bearer\s+[a-z0-9]|authorization\s*[:=]|access[_-]?token|session[_-]?id)"""
)
URL_RE = re.compile(r"https?://([A-Za-z0-9.-]+)")

errors = []
warnings = []


def error(message):
    errors.append(message)


def warn(message):
    warnings.append(message)


# ---------------------------------------------------------------- project file
def parse_objects(text):
    objects = {}
    inside = False
    lines = text.split("\n")
    i = 0
    while i < len(lines):
        line = lines[i]
        if line.strip() == "objects = {":
            inside = True
        m = re.match(r"^\t\t([0-9A-F]{24}) = \{$", line)
        if inside and m:
            body = []
            i += 1
            while lines[i] != "\t\t};":
                body.append(lines[i])
                i += 1
            if m.group(1) in objects:
                error(f"pbxproj: ID {m.group(1)} kommt doppelt vor")
            objects[m.group(1)] = "\n".join(body)
        i += 1
    return objects


def ids_in(body, key):
    m = re.search(key + r" = \((.*?)\);", body, re.S)
    return ID_RE.findall(m.group(1)) if m else []


def field(body, key):
    m = re.search(rf"(?<![A-Za-z]){key} = (\"[^\"]*\"|[^;\n]+);", body)
    return m.group(1).strip('"') if m else None


def file_paths(objects):
    """Maps file-reference id -> path relative to the repository root, following the group chain."""
    parent = {}
    for oid, body in objects.items():
        if "isa = PBXGroup" in body:
            for child in ids_in(body, "children"):
                parent[child] = oid

    def full_path(oid):
        parts = []
        current = oid
        seen = set()
        while current and current not in seen:
            seen.add(current)
            body = objects.get(current, "")
            p = field(body, "path")
            if p and field(body, "sourceTree") == "<group>":
                parts.append(p)
            current = parent.get(current)
        return "/".join(reversed(parts))

    return {oid: full_path(oid) for oid, body in objects.items() if "isa = PBXFileReference" in body}


def target_files(objects, refs, phase):
    result = set()
    for build_id in ids_in(objects[phase], "files"):
        ref = field(objects.get(build_id, ""), "fileRef")
        if ref is None or ref not in objects:
            error(f"pbxproj: Build-Datei {build_id} verweist auf nichts")
        elif ref in refs:
            result.add(refs[ref])
    return result


# ---------------------------------------------------------------- swift
def strip_comments_and_strings(source):
    source = re.sub(r"/\*.*?\*/", "", source, flags=re.S)
    source = re.sub(r'"""(.*?)"""', '""', source, flags=re.S)
    source = re.sub(r"//[^\n]*", "", source)
    return re.sub(r'"(?:\\.|[^"\\\n])*"', '""', source)


def declared_types(path):
    """Top-level type names declared in a Swift file (struct, class, enum, actor, protocol, typealias)."""
    import tree_sitter_swift
    from tree_sitter import Language, Parser

    parser = Parser(Language(tree_sitter_swift.language()))
    tree = parser.parse(path.read_bytes())
    names = []
    for node in tree.root_node.children:
        if node.type in ("class_declaration", "protocol_declaration", "typealias_declaration"):
            keyword = next((c.type for c in node.children if not c.is_named), "")
            if keyword == "extension":
                continue
            name = node.child_by_field_name("name")
            if name is not None:
                names.append(name.text.decode())
    return names


def main():
    text = PBX.read_text(encoding="utf-8")
    objects = parse_objects(text)
    refs = file_paths(objects)

    # 1. consistency
    for oid, body in objects.items():
        for referenced in ID_RE.findall(re.sub(r"^\s*", "", body)):
            if referenced != oid and referenced not in objects:
                error(f"pbxproj: {oid} verweist auf unbekannte ID {referenced}")
    for oid, path in refs.items():
        if "BUILT_PRODUCTS_DIR" in objects[oid]:
            continue
        if not (ROOT / path).exists():
            error(f"pbxproj: Datei fehlt auf der Festplatte: {path}")

    app = target_files(objects, refs, APP_PHASE)
    widget = target_files(objects, refs, WIDGET_PHASE)

    # 2. every swift file is compiled
    on_disk = {
        p.relative_to(ROOT).as_posix()
        for folder in ("VBCStainachDamen", "VBCStainachWidget")
        for p in (ROOT / folder).rglob("*.swift")
    }
    for path in sorted(on_disk - app - widget):
        error(f"nicht registriert (wird nirgends kompiliert): {path}")
    for path in sorted((app | widget) - on_disk):
        if path.endswith(".swift"):
            error(f"registriert, aber nicht vorhanden: {path}")

    # 3. syntax
    import swift_syntax

    for rel in sorted(on_disk):
        for line, col, kind, source_line in swift_syntax.problems(ROOT / rel):
            error(f"{rel}:{line}:{col}: {kind}: {source_line}")

    # 4. duplicate type names per target
    for label, files in (("App", app), ("Widget", widget)):
        seen = {}
        for rel in sorted(f for f in files if f.endswith(".swift")):
            for name in declared_types(ROOT / rel):
                if name in seen and seen[name] != rel:
                    error(f"Typ {name} doppelt im Ziel {label}: {seen[name]} und {rel}")
                seen.setdefault(name, rel)

    # 5. widget must not use app-only types
    app_only_types = {}
    for rel in sorted(app - widget):
        for name in declared_types(ROOT / rel):
            app_only_types[name] = rel
    for rel in sorted(widget):
        if not rel.endswith(".swift"):
            continue
        code = strip_comments_and_strings((ROOT / rel).read_text(encoding="utf-8"))
        words = set(re.findall(r"\b[A-Z][A-Za-z0-9_]*\b", code))
        for name in sorted(words & set(app_only_types)):
            error(f"Widget-Datei {rel} benutzt {name}, das nur die App kompiliert ({app_only_types[name]})")

    # 6. secrets and hosts
    for rel in sorted(on_disk):
        raw = (ROOT / rel).read_text(encoding="utf-8")
        code = re.sub(r"/\*.*?\*/", "", raw, flags=re.S)
        for number, line in enumerate(code.split("\n"), 1):
            stripped = line.strip()
            if stripped.startswith("//"):
                continue
            if SECRET_RE.search(re.sub(r"//.*", "", line)) and '"' in line:
                warn(f"{rel}:{number}: sieht nach Zugangsdaten aus, bitte prüfen: {stripped[:90]}")
            for host in URL_RE.findall(line):
                if host not in ALLOWED_HOSTS and not stripped.startswith("///"):
                    warn(f"{rel}:{number}: unbekannter Host {host}")

    # 7. references and argument labels
    import check_references

    problems_a, _unknown_names, problems_c = check_references.analyse()
    for rel, number, what in problems_a:
        error(f"{rel}:{number}: unbekannter Bezug {what}")
    for rel, number, what in problems_c:
        error(f"{rel}:{number}: Argument-Labels passen nicht: {what}")

    print(f"Ziele: App {len(app)} Dateien, Widget {len(widget)} Dateien, auf der Platte {len(on_disk)} Swift-Dateien")
    for message in warnings:
        print("WARNUNG:", message)
    for message in errors:
        print("FEHLER:", message)
    print("OK: keine Fehler." if not errors else f"{len(errors)} Fehler.")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())

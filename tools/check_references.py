#!/usr/bin/env python3
"""Cross-reference check for Swift sources, a stand-in for a compiler where none is available.

It does not type-check. It catches the typos and omissions that a compiler would report first:

  A. "Type.member" where Type is declared in the project but has no such member (static access, enum cases,
     nested types).
  B. ".name" member accesses in the checked files whose name is neither declared anywhere in the project, nor used in
     the baseline sources (files that are known to compile), nor on the allow-list. The names that remain have to be
     looked at by a person: they are either new SwiftUI/Foundation API or typos.
  C. Calls "Type.method(label: ...)" / "Type(label: ...)" of project functions and initialisers whose argument labels
     do not fit any declaration of that name.

Usage (from the repository root):
    python3 -I tools/check_references.py --baseline /path/to/known/good/checkout  [files or folders to check ...]

Without files the whole VBCStainachDamen and VBCStainachWidget folders are checked.
"""
import argparse
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

# Members every type can have through the standard library or SwiftUI protocols.
ALWAYS = {
    "self", "Type", "init", "allCases", "rawValue", "id", "hashValue", "description", "default", "none", "some",
    "isEmpty", "count", "first", "last", "map", "filter", "contains", "append", "min", "max",
}


def strip_code(src: str) -> str:
    """Removes comments and the text of string literals. Interpolations stay as code: "a \\(x.y) b" -> '"" (x.y)'."""
    out = []
    i = 0
    n = len(src)
    while i < n:
        if src.startswith('"""', i):
            j = src.find('"""', i + 3)
            j = n if j < 0 else j + 3
            body = src[i:j]
            out.append('""' + "\n" * body.count("\n"))
            for m in re.finditer(r"\\\(", body):
                depth, k = 1, m.end()
                while k < len(body) and depth:
                    depth += {"(": 1, ")": -1}.get(body[k], 0)
                    k += 1
                out.append(" (" + body[m.end():k - 1] + ") ")
            i = j
        elif src[i] == '"':
            j = i + 1
            interp = []
            while j < n and src[j] != '"' and src[j] != "\n":
                if src[j] == "\\" and j + 1 < n:
                    if src[j + 1] == "(":
                        depth, k = 1, j + 2
                        while k < n and depth:
                            depth += {"(": 1, ")": -1}.get(src[k], 0)
                            k += 1
                        interp.append(src[j + 2:k - 1])
                        j = k
                        continue
                    j += 2
                    continue
                j += 1
            out.append('""')
            for expression in interp:
                out.append(" (" + strip_code(expression) + ") ")
            i = j + 1
        elif src.startswith("//", i):
            j = src.find("\n", i)
            i = n if j < 0 else j
        elif src.startswith("/*", i):
            j = src.find("*/", i + 2)
            j = n if j < 0 else j + 2
            out.append("\n" * src.count("\n", i, j))
            i = j
        else:
            out.append(src[i])
            i += 1
    return "".join(out)


DECL = re.compile(r"\b(struct|enum|class|actor|protocol|extension)\s+([A-Za-z_][\w.]*)")


def blank_nested(body: str) -> str:
    """Keeps only the top level of a type body: everything inside nested braces is dropped."""
    out = []
    depth = 0
    for ch in body:
        if ch == "{":
            depth += 1
            if depth == 1:
                out.append("{}")
        elif ch == "}":
            depth -= 1
        elif depth == 0:
            out.append(ch)
    return "".join(out)


def find_blocks(code: str):
    """Yields (kind, name, body) for every type or extension, nested ones included."""
    for match in DECL.finditer(code):
        kind, name = match.group(1), match.group(2).split(".")[-1]
        j = match.end()
        # skip generics, inheritance and where clauses up to the opening brace of the body
        paren = 0
        while j < len(code):
            c = code[j]
            if c == "(":
                paren += 1
            elif c == ")":
                paren -= 1
            elif c == "{" and paren == 0:
                break
            elif c == "\n" and paren == 0 and kind != "extension":
                # a declaration may continue on the next line (inheritance list); look for the brace
                pass
            j += 1
        if j >= len(code):
            continue
        depth = 0
        k = j
        while k < len(code):
            if code[k] == "{":
                depth += 1
            elif code[k] == "}":
                depth -= 1
                if depth == 0:
                    break
            k += 1
        yield kind, name, code[j + 1:k]


MEMBER = re.compile(r"\b(?:func|var|let|typealias|struct|enum|class|actor|protocol)\s+`?([A-Za-z_]\w*)`?")
CASE = re.compile(r"(?m)^\s*(?:indirect\s+)?case\s+([^\n{]*)")
INIT = re.compile(r"\binit\s*[?(]")


def members_of(body: str) -> set:
    top = blank_nested(body)
    found = set(MEMBER.findall(top))
    for line in CASE.findall(top):
        line = re.sub(r"\([^)]*\)", "", line)
        for part in line.split(","):
            name = part.split("=")[0].strip()
            if re.fullmatch(r"[A-Za-z_]\w*", name):
                found.add(name)
    if INIT.search(top):
        found.add("init")
    return found


def load_sources(paths):
    files = []
    for p in paths:
        p = Path(p)
        if p.is_dir():
            files += sorted(p.rglob("*.swift"))
        elif p.suffix == ".swift":
            files.append(p)
    return files



# ---------------------------------------------------------------------------------------------
# C. Argument labels of calls
# ---------------------------------------------------------------------------------------------

def match_paren(text: str, start: int) -> int:
    """Index of the ")" that closes the "(" at `start` (or -1)."""
    depth = 0
    k = start
    while k < len(text):
        c = text[k]
        if c in "([{":
            depth += 1
        elif c in ")]}":
            depth -= 1
            if depth == 0:
                return k
        k += 1
    return -1


def split_top(text: str):
    """Splits at commas that are not nested in brackets, generics or closures."""
    parts, depth, cur, i = [], 0, [], 0
    while i < len(text):
        c = text[i]
        if text.startswith("->", i):
            cur.append("->")
            i += 2
            continue
        if c in "([{<":
            depth += 1
        elif c in ")]}>":
            depth -= 1
        if c == "," and depth == 0:
            parts.append("".join(cur))
            cur = []
        else:
            cur.append(c)
        i += 1
    if "".join(cur).strip():
        parts.append("".join(cur))
    return parts


class Param:
    def __init__(self, label, has_default, is_closure, variadic):
        self.label = label          # None for "_"
        self.has_default = has_default
        self.is_closure = is_closure
        self.variadic = variadic


def parse_params(text: str):
    params = []
    for raw in split_top(text):
        raw = raw.strip()
        if not raw:
            continue
        raw = re.sub(r"^(?:@\w+(?:\([^)]*\))?\s+)+", "", raw)
        head, _, rest = raw.partition(":")
        names = head.split()
        if not names:
            continue
        label = names[0]
        if label == "_":
            label = None
        type_text, _, default = rest.partition("=") if "=" in rest.replace("==", "") else (rest, "", "")
        type_text = type_text.strip()
        params.append(Param(label, bool(default.strip()) or type_text.endswith("?") and False,
                            "->" in type_text or "@escaping" in rest, type_text.endswith("...")))
    return params


FUNC = re.compile(r"\bfunc\s+`?([A-Za-z_]\w*)`?\s*(?:<[^>(]*>)?\s*\(")
INIT_DECL = re.compile(r"\binit\s*[?!]?\s*\(")


def signatures_in(code: str, pattern):
    """All (name, params) for the declarations that `pattern` finds in `code` (any depth)."""
    found = []
    for m in pattern.finditer(code):
        start = m.end() - 1
        end = match_paren(code, start)
        if end < 0:
            continue
        name = m.group(1) if m.lastindex else "init"
        found.append((name, parse_params(code[start + 1:end])))
    return found


STORED = re.compile(r"(?m)^[ \t]*((?:@\w+(?:\([^)]*\))?[ \t]+)*)((?:(?:public|internal|private|fileprivate|static|lazy|final|override)[ \t]+)*)(var|let)[ \t]+`?([A-Za-z_]\w*)`?[ \t]*(:[^=\n{]*)?(=[^\n]*)?(\{\})?")


def memberwise_init(top: str):
    """Parameters of the implicit memberwise initialiser of a struct (None when it cannot be told)."""
    params = []
    for m in STORED.finditer(top):
        wrappers, modifiers, keyword, name, type_part, default, computed = m.groups()
        if computed or "static" in modifiers or "lazy" in modifiers:
            continue
        if re.search(r"@(Environment|EnvironmentObject|FocusState|Namespace|ScaledMetric|AppStorage|SceneStorage)\b", wrappers) and "private" in modifiers:
            continue
        if "private" in modifiers or "fileprivate" in modifiers:
            if "@" in wrappers or default:
                continue
        if re.search(r"@Environment\b", wrappers):
            continue
        if keyword == "let" and default:
            continue
        has_default = bool(default) or (keyword == "var" and type_part and type_part.strip().endswith("?"))
        params.append(Param(name, bool(has_default), "->" in (type_part or ""), False))
    return params


def labels_of_call(args_text: str):
    labels = []
    for raw in split_top(args_text):
        m = re.match(r"\s*([A-Za-z_]\w*)\s*:(?!:)", raw)
        labels.append(m.group(1) if m else None)
    return labels


def fits(params, labels, trailing: bool) -> bool:
    plist = list(params)
    if trailing:
        # a trailing closure fills the last parameter that takes a closure
        for index in range(len(plist) - 1, -1, -1):
            if plist[index].is_closure:
                plist.pop(index)
                break
        else:
            return False
    i = 0
    for param in plist:
        if param.variadic:
            while i < len(labels) and labels[i] is None and param.label is None:
                i += 1
            continue
        if i < len(labels) and labels[i] == param.label:
            i += 1
        elif param.has_default:
            continue
        else:
            return False
    return i == len(labels)


def check_calls(check_files, project_files, root):
    funcs = {}          # (type or None, name) -> list of param lists
    by_name = {}        # name -> list of param lists
    inits = {}          # type -> list of param lists
    structs = set()
    declared_here = set()
    for f in project_files:
        for kind, name, _ in find_blocks(strip_code(f.read_text(encoding="utf-8"))):
            if kind != "extension":
                declared_here.add(name)
    for f in project_files:
        code = strip_code(f.read_text(encoding="utf-8"))
        for kind, name, body in find_blocks(code):
            top = blank_nested(body)
            for fname, params in signatures_in(top, FUNC):
                funcs.setdefault((name, fname), []).append(params)
                by_name.setdefault(fname, []).append(params)
            if name not in declared_here:
                continue
            for _, params in signatures_in(top, INIT_DECL):
                inits.setdefault(name, []).append(params)
            if kind == "struct" and not any(True for _ in signatures_in(top, INIT_DECL)):
                inits.setdefault(name, []).append(memberwise_init(top))
            if kind == "struct":
                structs.add(name)
        for fname, params in signatures_in(blank_nested(code), FUNC):
            funcs.setdefault((None, fname), []).append(params)
            by_name.setdefault(fname, []).append(params)
    # initialisers declared in extensions of a struct do not remove the memberwise one: add it back
    for f in project_files:
        code = strip_code(f.read_text(encoding="utf-8"))
        for kind, name, body in find_blocks(code):
            if kind == "struct":
                top = blank_nested(body)
                if any(True for _ in signatures_in(top, INIT_DECL)):
                    pass
    problems = []
    call = re.compile(r"(?<![\w])((?:[A-Z]\w*\.)*)([A-Za-z_]\w*)\s*\(")
    for f in check_files:
        code = strip_code(f.read_text(encoding="utf-8"))
        rel = f.relative_to(root) if root in f.parents else f
        for m in call.finditer(code):
            qualifier, name = m.group(1), m.group(2)
            start = m.end() - 1
            end = match_paren(code, start)
            if end < 0:
                continue
            line = code.count("\n", 0, m.start()) + 1
            before = code[max(0, m.start() - 12):m.start()]
            if re.search(r"\b(func|init|case|enum|struct|class|extension)\s*$", before):
                continue
            labels = labels_of_call(code[start + 1:end])
            trailing = bool(re.match(r"\s*\{", code[end + 1:end + 40]))
            qualifier_type = qualifier.rstrip(".").split(".")[-1] if qualifier else None
            candidates = None
            what = None
            if name[0].isupper() and not qualifier:
                if name in inits and any(True for _ in inits[name]):
                    candidates, what = inits[name], name + "(...)"
            elif qualifier_type and qualifier_type in structs | set(t for t, _ in funcs if t):
                if (qualifier_type, name) in funcs:
                    candidates, what = funcs[(qualifier_type, name)], qualifier + name + "(...)"
                elif name[0].isupper() and name in inits:
                    candidates, what = inits[name], name + "(...)"
            elif not qualifier:
                if (None, name) in funcs:
                    candidates, what = funcs[(None, name)], name + "(...)"
            if candidates is None:
                continue
            if any(fits(p, labels, False) or (trailing and fits(p, labels, True)) for p in candidates):
                continue
            shown = ", ".join((l + ":") if l else "_" for l in labels)
            problems.append((rel, line, "%s  Aufruf mit (%s)" % (what, shown)))
    return problems


def analyse(paths=None, baseline=None, allow_file=None):
    """Runs the three checks. Returns (problems_a, unknown_b, problems_c)."""
    project_files = load_sources([ROOT / "VBCStainachDamen", ROOT / "VBCStainachWidget"])
    check_files = load_sources(paths) if paths else project_files

    types = {}      # name -> set of members (declared types and extensions together)
    declared = set()
    declared_types = set()
    for f in project_files:
        code = strip_code(f.read_text(encoding="utf-8"))
        for kind, name, body in find_blocks(code):
            members = members_of(body)
            types.setdefault(name, set()).update(members)
            declared |= members
            declared.add(name)
            if kind != "extension":
                declared_types.add(name)
        # free functions and top-level constants
        declared |= set(MEMBER.findall(blank_nested(code)))

    # names that the baseline (compiling) sources use
    baseline_names = set()
    if baseline:
        for f in load_sources([Path(baseline) / "VBCStainachDamen", Path(baseline) / "VBCStainachWidget"]):
            code = strip_code(f.read_text(encoding="utf-8"))
            baseline_names |= set(re.findall(r"\.\s*([A-Za-z_]\w*)", code))
    allow = set()
    allow_path = Path(allow_file) if allow_file else ROOT / "tools" / "known_names.txt"
    if allow_path.exists():
        allow = {line.strip() for line in allow_path.read_text(encoding="utf-8").splitlines()
                 if line.strip() and not line.startswith("#")}

    problems_a = []
    unknown_b = {}
    problems_c = []

    for f in check_files:
        text = f.read_text(encoding="utf-8")
        code = strip_code(text)
        rel = f.relative_to(ROOT) if ROOT in f.parents else f
        for number, line in enumerate(code.split("\n"), start=1):
            # A: Type.member
            for m in re.finditer(r"(?<![\w.])([A-Z]\w*)\.([A-Za-z_]\w*)", line):
                type_name, member = m.group(1), m.group(2)
                if type_name in declared_types and member not in ALWAYS and member not in types.get(type_name, set()):
                    # protocol-provided members (Identifiable, CaseIterable ...) are accepted via ALWAYS
                    problems_a.append((rel, number, type_name + "." + member))
            # B: every member access
            for m in re.finditer(r"(?<![A-Za-z0-9_])\.\s*([A-Za-z_]\w*)|(?<=[\w)\]?!])\.([A-Za-z_]\w*)", line):
                name = m.group(1) or m.group(2)
                if name in declared or name in baseline_names or name in allow or name in ALWAYS:
                    continue
                if re.fullmatch(r"\d+", name):
                    continue
                unknown_b.setdefault(name, []).append((rel, number))

    problems_c = check_calls(check_files, project_files, ROOT)
    return problems_a, unknown_b, problems_c


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--baseline", help="checkout of sources known to compile (used for the allow-list)")
    parser.add_argument("--allow", default=str(ROOT / "tools" / "known_names.txt"), help="extra allowed names")
    parser.add_argument("paths", nargs="*")
    args = parser.parse_args()

    problems_a, unknown_b, problems_c = analyse(args.paths, args.baseline, args.allow)

    print("A. Type.member ohne Deklaration: %d" % len(problems_a))
    for rel, number, what in problems_a:
        print("   %s:%d  %s" % (rel, number, what))

    print("B. Namen ohne Deklaration und ohne Vorkommen in der Basis: %d" % len(unknown_b))
    for name in sorted(unknown_b):
        where = unknown_b[name][0]
        print("   .%-28s %s:%d%s" % (name, where[0], where[1], "  (+%d)" % (len(unknown_b[name]) - 1) if len(unknown_b[name]) > 1 else ""))

    print("C. Aufrufe mit unpassenden Argument-Labels: %d" % len(problems_c))
    for rel, number, what in problems_c:
        print("   %s:%d  %s" % (rel, number, what))

    return 1 if (problems_a or problems_c) else 0


if __name__ == "__main__":
    sys.exit(main())

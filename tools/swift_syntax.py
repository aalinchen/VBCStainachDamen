#!/usr/bin/env python3
"""Syntax check for Swift files without a compiler (tree-sitter-swift).

Finds syntax errors only (unbalanced braces, broken expressions, missing tokens). It does NOT type-check:
unknown symbols, wrong argument labels or type mismatches are only found by the Xcode build.

Usage: python3 -I tools/swift_syntax.py [file-or-folder ...]
"""
import sys
from pathlib import Path

import tree_sitter_swift
from tree_sitter import Language, Parser

LANGUAGE = Language(tree_sitter_swift.language())


def parser() -> Parser:
    p = Parser(LANGUAGE)
    return p


def problems(path: Path):
    """Returns a list of (line, column, kind, source-line) for ERROR and MISSING nodes."""
    source = path.read_bytes()
    tree = parser().parse(source)
    lines = source.decode("utf-8", errors="replace").split("\n")
    found = []

    def walk(node):
        if node.is_missing:
            found.append((node.start_point[0] + 1, node.start_point[1] + 1, "fehlt: " + node.type))
        elif node.type == "ERROR":
            found.append((node.start_point[0] + 1, node.start_point[1] + 1, "Syntaxfehler"))
            return  # do not descend: the children are noise
        for child in node.children:
            if child.has_error or child.is_missing:
                walk(child)

    if tree.root_node.has_error:
        walk(tree.root_node)
    return [(ln, col, kind, lines[ln - 1].strip()[:110] if ln - 1 < len(lines) else "") for ln, col, kind in found]


def swift_files(args):
    roots = [Path(a) for a in args] or [Path("VBCStainachDamen"), Path("VBCStainachWidget")]
    for root in roots:
        if root.is_file():
            yield root
        else:
            yield from sorted(root.rglob("*.swift"))


def main(argv):
    total = 0
    for path in swift_files(argv):
        for ln, col, kind, text in problems(path):
            total += 1
            print(f"{path}:{ln}:{col}: {kind}: {text}")
    print(f"{total} Syntaxprobleme" if total else "Keine Syntaxprobleme gefunden.")
    return 1 if total else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

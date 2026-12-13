#!/usr/bin/env python3
"""Registers Swift files in VBCStainachDamen.xcodeproj/project.pbxproj without Xcode.

A file has to be entered in four places: PBXFileReference, PBXBuildFile, its group and the Sources phase of
each target that compiles it. This script does all four and creates missing sub-groups. Running it twice
changes nothing.

Usage (from the repository root):
    python3 -I tools/register_files.py --target app    VBCStainachDamen/Domain/Provenance.swift ...
    python3 -I tools/register_files.py --target both   VBCStainachDamen/Domain/Season.swift
    python3 -I tools/register_files.py --target widget VBCStainachWidget/Other.swift

--target app    app only (default; use this unless the widget really needs the file)
--target widget widget extension only
--target both   app and widget extension
"""
import argparse
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PBX = ROOT / "VBCStainachDamen.xcodeproj" / "project.pbxproj"

GROUPS = {
    "VBCStainachDamen": "000000000000000000000010",
    "VBCStainachWidget": "000000000000000000000011",
}
SOURCES = {
    "app": "000000000000000000000013",
    "widget": "000000000000000000000014",
}
ID_RE = re.compile(r"[0-9A-F]{24}")


def block_bounds(text: str, object_id: str):
    """Start and end index of the object block `\\t\\tID = {` ... `\\n\\t\\t};`."""
    start = text.index(f"\t\t{object_id} = {{\n")
    end = text.index("\n\t\t};", start) + len("\n\t\t};")
    return start, end


def block(text: str, object_id: str) -> str:
    start, end = block_bounds(text, object_id)
    return text[start:end]


def list_ids(body: str, key: str):
    match = re.search(key + r" = \((.*?)\);", body, re.S)
    return ID_RE.findall(match.group(1)) if match else []


def insert_into_list(text: str, object_id: str, key: str, new_id: str) -> str:
    """Appends `new_id` to the list `key = ( ... );` of the given object (one id per line)."""
    start, end = block_bounds(text, object_id)
    body = text[start:end]
    open_at = body.index(key + " = (")
    close_at = body.index("\n\t\t)", open_at)  # closing parenthesis of the multi-line list
    body = body[: close_at + 1] + f"\t\t\t{new_id},\n" + body[close_at + 1:]
    return text[:start] + body + text[end:]


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--target", choices=["app", "widget", "both"], default="app")
    parser.add_argument("files", nargs="+", help="Swift files relative to the repository root")
    args = parser.parse_args()

    text = PBX.read_text(encoding="utf-8")
    next_number = max(int(i, 16) for i in ID_RE.findall(text)) + 1

    def new_id() -> str:
        nonlocal next_number
        value = f"{next_number:024X}"
        next_number += 1
        return value

    targets = ["app", "widget"] if args.target == "both" else [args.target]
    added = []

    for file_arg in args.files:
        path = Path(file_arg)
        if path.is_absolute():
            path = path.relative_to(ROOT)
        if not (ROOT / path).is_file():
            print(f"FEHLER: {path} existiert nicht", file=sys.stderr)
            return 2
        parts = path.parts
        if parts[0] not in GROUPS:
            print(f"FEHLER: {path} liegt nicht in VBCStainachDamen/ oder VBCStainachWidget/", file=sys.stderr)
            return 2

        # 1. group chain (create missing sub-groups)
        group_id = GROUPS[parts[0]]
        for folder in parts[1:-1]:
            found = None
            for child in list_ids(block(text, group_id), "children"):
                try:
                    child_block = block(text, child)
                except ValueError:
                    continue
                if "isa = PBXGroup" in child_block and re.search(rf"path = {re.escape(folder)};", child_block):
                    found = child
                    break
            if found is None:
                found = new_id()
                group_object = (
                    f"\t\t{found} = {{\n"
                    f"isa = PBXGroup; children = (\n"
                    f"\t\t); path = {folder}; sourceTree = \"<group>\";\n"
                    f"\t\t}};\n"
                )
                text = text.replace("\t};\n\trootObject", group_object + "\t};\n\trootObject", 1)
                text = insert_into_list(text, group_id, "children", found)
                added.append(f"Gruppe {folder}")
            group_id = found

        # 2. file reference
        name = parts[-1]
        file_ref = None
        for child in list_ids(block(text, group_id), "children"):
            child_block = block(text, child)
            if "isa = PBXFileReference" in child_block and re.search(rf"path = {re.escape(name)};", child_block):
                file_ref = child
                break
        if file_ref is None:
            file_ref = new_id()
            ref_object = (
                f"\t\t{file_ref} = {{\n"
                f"isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = {name}; sourceTree = \"<group>\";\n"
                f"\t\t}};\n"
            )
            text = text.replace("\t};\n\trootObject", ref_object + "\t};\n\trootObject", 1)
            text = insert_into_list(text, group_id, "children", file_ref)
            added.append(f"Datei {path}")

        # 3. build files + sources phases
        for target in targets:
            phase_id = SOURCES[target]
            in_phase = False
            for build_id in list_ids(block(text, phase_id), "files"):
                if f"fileRef = {file_ref};" in block(text, build_id):
                    in_phase = True
                    break
            if in_phase:
                continue
            build_id = new_id()
            build_object = (
                f"\t\t{build_id} = {{\n"
                f"isa = PBXBuildFile; fileRef = {file_ref};\n"
                f"\t\t}};\n"
            )
            text = text.replace("\t};\n\trootObject", build_object + "\t};\n\trootObject", 1)
            text = insert_into_list(text, phase_id, "files", build_id)
            added.append(f"  -> Ziel {target}: {name}")

    PBX.write_text(text, encoding="utf-8")
    print("\n".join(added) if added else "Nichts zu tun: alles war schon registriert.")
    return 0


if __name__ == "__main__":
    sys.exit(main())

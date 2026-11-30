#!/usr/bin/env python3
"""Static sanity checks for the theme's QML/JS. This is NOT a Qt parser and NOT a substitute for
qmllint or for loading the theme (preview.sh); it catches typos and wiring mistakes:

  * balanced (), [], {} in every file (strings and comments ignored)
  * imports: every import carries a version where Qt 5 needs one, and only the allowed modules are used
    (root Main.qml: QtQuick 2.15 only; v6: + Shapes/Effects unversioned; v5: + Shapes 1.15, QtGraphicalEffects 1.15)
  * theme/v5 is exactly what tools/make_v5.py generates from theme/v6
  * every capitalised type that is instantiated is a known Qt type or a local component file
  * every `theme.xyz` used anywhere exists in Theme.qml
  * every `root.xyz` used in a file is declared in that file (or is a standard Item member)
  * properties assigned on a local component instance exist in that component
  * Glyphs.js / MorphShapes.js parse as JavaScript (when node is available)

    python3 tests/check_qml.py
"""

import re
import shutil
import subprocess
import sys
from pathlib import Path

THEME = Path(__file__).resolve().parent.parent / "theme"

QT_TYPES = {
    "Item", "Rectangle", "Text", "Image", "Repeater", "ListView", "Column", "Row", "Timer", "MouseArea",
    "FocusScope", "Loader", "Gradient", "GradientStop", "QtObject", "TextInput", "HoverHandler", "TapHandler",
    "SequentialAnimation", "ParallelAnimation", "NumberAnimation", "SpringAnimation", "ColorAnimation",
    "PauseAnimation", "ScriptAction", "PropertyAction", "Behavior", "Translate", "Connections",
    "Shape", "ShapePath", "PathPolyline", "PathSvg", "MultiEffect", "ShaderEffect", "ShaderEffectSource",
}
ALLOWED_IMPORTS = {
    ".": {"QtQuick 2.15"},
    "v6": {"QtQuick 2.15", "QtQuick.Shapes", "QtQuick.Effects"},
    "v5": {"QtQuick 2.15", "QtQuick.Shapes 1.15"},
}
ITEM_MEMBERS = {
    "width", "height", "x", "y", "z", "opacity", "scale", "rotation", "visible", "enabled", "focus",
    "activeFocus", "implicitWidth", "implicitHeight", "forceActiveFocus", "parent", "children", "data",
    "anchors", "clip", "layer", "transform", "transformOrigin", "smooth", "antialiasing", "state",
}


def strip(src):
    """Remove comments and string contents, keep structure."""
    out = []
    i, n = 0, len(src)
    while i < n:
        c = src[i]
        if src.startswith("//", i):
            while i < n and src[i] != "\n":
                i += 1
        elif src.startswith("/*", i):
            j = src.find("*/", i + 2)
            i = n if j < 0 else j + 2
        elif c in "\"'":
            q = c
            i += 1
            while i < n and src[i] != q:
                i += 2 if src[i] == "\\" else 1
            i += 1
            out.append('""')
        else:
            out.append(c)
            i += 1
    return "".join(out)


def declared(src):
    names = set(re.findall(r"^\s*(?:readonly\s+|default\s+|required\s+)*property\s+(?:alias\s+)?[\w.<>]+\s+(\w+)", src, re.M))
    names |= set(re.findall(r"^\s*signal\s+(\w+)", src, re.M))
    names |= set(re.findall(r"^\s*function\s+(\w+)", src, re.M))
    return names


def blocks(src):
    """Yield (type, body_text) for every `Type {` ... `}` block, nested ones included."""
    for m in re.finditer(r"(?m)^(\s*)([A-Z]\w*)\s*\{", src):
        depth, i = 1, m.end()
        while i < len(src) and depth:
            depth += {"{": 1, "}": -1}.get(src[i], 0)
            i += 1
        yield m.group(2), src[m.end():i - 1]


def immediate_assignments(body):
    """Property names assigned directly in this block body (depth 0), ignoring nested blocks."""
    names, depth = set(), 0
    for line in body.splitlines():
        if depth == 0:
            m = re.match(r"\s*([a-z]\w*)\s*:", line)
            if m:
                names.add(m.group(1))
        depth += line.count("{") - line.count("}")
        depth += line.count("[") - line.count("]")
    return names


def check_dir(sub, errors):
    folder = THEME if sub == "." else THEME / sub
    files = sorted(folder.glob("*.qml")) if sub != "." else [THEME / "Main.qml"]
    local_types = {f.stem for f in files}
    texts = {f.name: strip(f.read_text()) for f in files}
    members = {f.stem: declared(texts[f.name]) for f in files}
    theme_members = members.get("Theme", set())
    label = "theme/" + ("" if sub == "." else sub + "/")

    for f in files:
        src = texts[f.name]
        where = label + f.name
        for o, c in ("()", "[]", "{}"):
            if src.count(o) != src.count(c):
                errors.append("%s: unbalanced %s%s (%d vs %d)" % (where, o, c, src.count(o), src.count(c)))
        for m in re.finditer(r'^import\s+("?)([^\s"]+)\1(?:\s+([0-9][0-9.]*))?(?:\s+as\s+\w+)?\s*$', f.read_text(), re.M):   # raw text: strip() blanks string contents
            target, version = m.group(2), m.group(3)
            if target.endswith(".js"):
                if not (f.parent / target).resolve().is_file():
                    errors.append("%s: imports missing file %s" % (where, target))
            else:
                spec = target + (" " + version if version else "")
                if spec not in ALLOWED_IMPORTS[sub]:
                    errors.append("%s: import '%s' not allowed here (allowed: %s)" % (where, spec, ", ".join(sorted(ALLOWED_IMPORTS[sub]))))
        # a property named on<Uppercase>... is mistaken for a signal handler by QML and silently never gets
        # its value (it stays black for colours). This was the cause of the black text; never declare one.
        for m in re.finditer(r"^\s*(?:(?:readonly|default|required)\s+)*property\s+(?:alias\s+)?[\w.<>]+\s+(on[A-Z]\w*)", src, re.M):
            errors.append("%s: property '%s' starts with 'on' + uppercase, QML treats that like a signal handler (it stays at its default value)" % (where, m.group(1)))
        # the same function or property declared twice IN THE SAME OBJECT is a QML error
        decl = re.compile(r"^\s*(?:(?:readonly|default|required)\s+)*(?:property\s+(?:alias\s+)?[\w.<>]+\s+|function\s+)(\w+)")
        stack, counter, seen = [0], 0, {}
        for line in src.splitlines():
            m = decl.match(line)
            if m:
                key = (stack[-1], m.group(1))
                seen[key] = seen.get(key, 0) + 1
            for ch in line:
                if ch == "{":
                    counter += 1
                    stack.append(counter)
                elif ch == "}" and len(stack) > 1:
                    stack.pop()
        for (_, name), n in seen.items():
            if n > 1:
                errors.append("%s: '%s' is declared %d times in one object" % (where, name, n))
        for typ, _ in blocks(src):
            if typ not in QT_TYPES and typ not in local_types:
                errors.append("%s: unknown type %s" % (where, typ))
        if "theme_members" and sub != ".":
            if f.name != "Theme.qml":
                for m in re.finditer(r"\btheme\.(\w+)", src):
                    if m.group(1) not in theme_members:
                        errors.append("%s: theme.%s is not defined in Theme.qml" % (where, m.group(1)))
            for m in re.finditer(r"\bappTheme\.(\w+)", src):
                if m.group(1) not in theme_members:
                    errors.append("%s: appTheme.%s is not defined in Theme.qml" % (where, m.group(1)))
        if re.search(r"\bid:\s*root\b", src):
            own = members[f.stem]
            for m in re.finditer(r"\broot\.(\w+)", src):
                name = m.group(1)
                if name not in own and name not in ITEM_MEMBERS:
                    errors.append("%s: root.%s is not declared in this file" % (where, name))
        for typ, body in blocks(src):
            if typ in local_types and typ != f.stem:
                allowed = members[typ] | ITEM_MEMBERS | {"id"}
                for name in immediate_assignments(body):
                    if name.startswith("on") and name[2:3].isupper():
                        continue
                    if name not in allowed:
                        errors.append("%s: %s has no property '%s'" % (where, typ, name))

    # Variants must be loadable by the root Main.qml
    for f in files:
        for m in re.finditer(r'source:\s*"([^"]+\.qml)"', f.read_text()):
            if not (f.parent / m.group(1)).is_file():
                errors.append("%s: references missing file %s" % (label + f.name, m.group(1)))
    return len(files)


def main():
    errors = []
    n = check_dir(".", errors) + check_dir("v6", errors) + check_dir("v5", errors)

    # the loader in Main.qml must point at files that exist
    main_src = (THEME / "Main.qml").read_text()
    for variant in re.findall(r'"(v[0-9]/Main\.qml)"', main_src):
        if not (THEME / variant).is_file():
            errors.append("Main.qml: variant %s missing" % variant)

    # v5 must be exactly what the generator produces
    gen = subprocess.run([sys.executable, str(THEME.parent / "tools" / "make_v5.py"), "--check"], capture_output=True, text=True)
    if gen.returncode != 0:
        errors.append(gen.stdout.strip() or "make_v5.py --check failed")

    meta = (THEME / "metadata.desktop").read_text()
    main_script = re.search(r"^MainScript=(.+)$", meta, re.M).group(1).strip()
    cfg_file = re.search(r"^ConfigFile=(.+)$", meta, re.M).group(1).strip()
    for needed in (main_script, cfg_file):
        if not (THEME / needed).is_file():
            errors.append("metadata.desktop references missing file %s" % needed)

    node = shutil.which("node")
    if node:
        for js in sorted(THEME.glob("*.js")):
            code = re.sub(r"^\.pragma library\s*$", "", js.read_text(), flags=re.M)
            r = subprocess.run([node, "--check", "-"], input=code, text=True, capture_output=True)
            if r.returncode != 0:
                errors.append("%s: JavaScript syntax error: %s" % (js.name, r.stderr.strip().splitlines()[0] if r.stderr else "?"))
    else:
        print("note: node not found, JavaScript syntax not checked")

    print("checked %d QML files (root + v6 + v5), %d JS files" % (n, len(list(THEME.glob("*.js")))))
    if errors:
        print("\n".join("ERROR " + e for e in errors))
        return 1
    print("static checks passed (this is NOT a substitute for loading the theme in SDDM test mode)")
    return 0


if __name__ == "__main__":
    sys.exit(main())

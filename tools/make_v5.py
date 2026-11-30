#!/usr/bin/env python3
"""Generate theme/v5 (Qt 5 greeter) from theme/v6 (Qt 6 greeter).

The two variants differ only in the Qt Quick module imports:
  * `import QtQuick.Shapes`  ->  `import QtQuick.Shapes 1.15`
  * AvatarMasked.qml: QtQuick.Effects MultiEffect  ->  a ShaderEffect circle mask (no extra package)
  * ThemeReveal.qml:  QtQuick.Effects MultiEffect  ->  a ShaderEffect with a growing circular hole
Everything else is byte-for-byte identical, so edit theme/v6 and re-run this script.

    python3 tools/make_v5.py            write theme/v5
    python3 tools/make_v5.py --check    exit 1 if theme/v5 is out of date
"""

import re
import sys
from pathlib import Path

THEME = Path(__file__).resolve().parent.parent / "theme"
HEADER = "// GENERATED from ../v6 by tools/make_v5.py - edit the v6 file and regenerate, do not edit this one.\n"

AVATAR_MASKED_QT5 = HEADER + """import QtQuick 2.15

// Avatar photo clipped to a circle on a Qt 5 greeter. No extra package is needed: a ShaderEffect
// with an inline GLSL fragment shader does the masking (Qt 5 accepts shader source strings).
// If the shader cannot be used (software rendering, compile error), `ready` stays false and the
// user's initial is shown instead.
Item {
    id: root

    property url source
    readonly property bool ready: photo.status === Image.Ready && mask.status === ShaderEffect.Compiled

    // The photo, cropped to fill a square; rendered to a texture and never shown directly.
    Item {
        id: holder
        anchors.fill: parent
        visible: false
        layer.enabled: true

        Image {
            id: photo
            anchors.fill: parent
            source: root.source
            sourceSize: Qt.size(256, 256)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            smooth: true
            mipmap: true

            onStatusChanged: {
                if (status === Image.Error)
                    console.warn("pixel-bubble: avatar picture could not be loaded from " + source);
                else if (status === Image.Ready)
                    console.log("pixel-bubble: avatar picture loaded");
            }
        }
    }

    ShaderEffect {
        id: mask
        anchors.fill: parent
        // visible as soon as the photo is there; the shader is only compiled once the item is rendered,
        // so visibility must not depend on the compile status (that would never become true)
        visible: photo.status === Image.Ready
        property variant src: holder
        property real edge: 1.5 / Math.max(1, width)

        fragmentShader: "
            varying highp vec2 qt_TexCoord0;
            uniform sampler2D src;
            uniform lowp float qt_Opacity;
            uniform highp float edge;
            void main() {
                highp float d = distance(qt_TexCoord0, vec2(0.5));
                lowp float a = 1.0 - smoothstep(0.5 - edge, 0.5, d);
                gl_FragColor = texture2D(src, qt_TexCoord0) * a * qt_Opacity;
            }"

        onStatusChanged: {
            if (status === ShaderEffect.Error)
                console.warn("pixel-bubble: avatar mask shader failed: " + log);
        }
    }
}
"""


REVEAL_SHADER_QT5 = """    // Qt 5: a ShaderEffect draws the old look everywhere outside the growing circle.
    ShaderEffect {
        anchors.fill: parent
        property variant src: snap
        property point center: Qt.point(root.cx, root.cy)
        property real hole: root.radius
        property size extent: Qt.size(width, height)

        fragmentShader: "
            varying highp vec2 qt_TexCoord0;
            uniform sampler2D src;
            uniform lowp float qt_Opacity;
            uniform highp vec2 center;
            uniform highp float hole;
            uniform highp vec2 extent;
            void main() {
                highp float d = distance(qt_TexCoord0 * extent, center);
                lowp float a = smoothstep(hole - 1.0, hole + 1.0, d);
                gl_FragColor = texture2D(src, qt_TexCoord0) * a * qt_Opacity;
            }"
    }
}
"""

# files that import QtQuick.Effects in v6 and have a hand-written Qt 5 counterpart
EFFECTS_FILES = ("AvatarMasked.qml", "ThemeReveal.qml")


def transform(name, text):
    if name == "AvatarMasked.qml":
        return AVATAR_MASKED_QT5
    if name == "ThemeReveal.qml":
        cut = text.index("    // the hole: opaque inside the circle")
        body = text[:cut].replace("import QtQuick.Effects\n", "") + REVEAL_SHADER_QT5
        return HEADER + body
    if re.search(r"(?m)^import QtQuick\.Effects", text):
        raise SystemExit("%s imports QtQuick.Effects; only %s may (they have Qt 5 replacements)" % (name, ", ".join(EFFECTS_FILES)))
    text = re.sub(r"(?m)^import QtQuick\.Shapes$", "import QtQuick.Shapes 1.15", text)
    return HEADER + text


def expected():
    out = {}
    for p in sorted((THEME / "v6").glob("*.qml")):
        out[p.name] = transform(p.name, p.read_text())
    return out


def main():
    want = expected()
    v5 = THEME / "v5"
    if "--check" in sys.argv:
        bad = []
        have = {p.name: p.read_text() for p in v5.glob("*.qml")} if v5.is_dir() else {}
        for name, text in want.items():
            if have.get(name) != text:
                bad.append(name)
        bad += [n for n in have if n not in want]
        if bad:
            print("theme/v5 is out of date (run tools/make_v5.py): " + ", ".join(sorted(bad)))
            return 1
        print("theme/v5 is up to date")
        return 0
    v5.mkdir(exist_ok=True)
    for old in v5.glob("*.qml"):
        if old.name not in want:
            old.unlink()
    for name, text in want.items():
        (v5 / name).write_text(text)
    print("wrote %d files to %s" % (len(want), v5))
    return 0


if __name__ == "__main__":
    sys.exit(main())

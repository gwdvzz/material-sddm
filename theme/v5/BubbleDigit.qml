// GENERATED from ../v6 by tools/make_v5.py - edit the v6 file and regenerate, do not edit this one.
import QtQuick 2.15
import QtQuick.Shapes 1.15
import "../Glyphs.js" as Glyphs

// One bubble digit in the Pixel "Bubble" style: a very fat round stroke (so counters shrink to a
// slit or a dot) with a thin dark line and a wide light ring around it, like a sticker. The same
// polyline is stroked three times: ring, line, fill. The visible digit occupies glyphHeight x
// glyphWidth; the item is larger (pad) so the ring and the springy overshoot of a morph are never
// clipped by the MSAA layer bounds.
Item {
    id: root

    property int digit: 0
    property color fillColor: "white"
    property color lineColor: "black"
    property color ringColor: "white"
    property real glyphHeight: 160
    property int introDelay: 0           // ms before the first "form" animation
    property bool active: true           // the first "form" animation waits until this is true
    property int wiggleSign: 1           // direction of the jiggle, alternated per digit

    readonly property real glyphWidth: glyphHeight * Glyphs.BOX_W / Glyphs.BOX_H
    readonly property real pad: glyphHeight * 0.20
    readonly property real unit: glyphHeight / Glyphs.BOX_H

    width: glyphWidth + 2 * pad
    height: glyphHeight + 2 * pad

    property var fromPts: []
    property var toPts: []
    property real morph: 1
    property bool ready: false

    // The 4: its counter is narrower than the stroke, so the fill would close it. A small window is
    // drawn on top instead; holeWeight follows the morph (0 = none, 1 = full size).
    property real fromHole: 0
    property real toHole: 0
    readonly property real holeWeight: Math.max(0, Math.min(1.12, fromHole + (toHole - fromHole) * morph))
    property var holePath: []

    // jiggle (hover / tap on the clock): a quick rotation and squash that settle like jelly
    property real wobble: 0
    property real squash: 0
    rotation: wobble
    scale: 1 + squash
    transformOrigin: Item.Center

    function wiggle(delay) {
        jiggle.stop();
        pauseJiggle.duration = delay;
        jiggle.start();
    }

    layer.enabled: true
    layer.samples: 4
    layer.smooth: true

    function rebuild() {
        if (!ready)
            return;
        var p = Glyphs.blend(fromPts, toPts, morph);
        var s = unit;
        var arr = [];
        for (var i = 0; i < p.length; i += 2)
            arr.push(Qt.point(pad + p[i] * s, pad + p[i + 1] * s));
        polyRing.path = arr;
        polyLine.path = arr;
        polyFill.path = arr;
    }

    function rebuildHole() {
        var g = Glyphs.fourHole().pts;
        var arr = [];
        for (var i = 0; i < g.length; i += 2)
            arr.push(Qt.point(g[i] * unit, g[i + 1] * unit));
        holePath = arr;
    }

    onMorphChanged: rebuild()
    onGlyphHeightChanged: {
        rebuild();
        rebuildHole();
    }

    onDigitChanged: {
        if (!ready)
            return;
        // Start from whatever is on screen right now so an interrupted morph stays continuous.
        fromPts = Glyphs.blend(fromPts, toPts, morph);
        toPts = Glyphs.glyph(digit);
        fromHole = holeWeight;
        toHole = Glyphs.holeOf(digit);
        runMorph(0);
    }

    function runMorph(delay) {
        anim.stop();
        pause.duration = delay;
        morph = 0;
        anim.start();
    }

    Component.onCompleted: {
        toPts = Glyphs.glyph(digit);
        // The digit "forms" out of a different one when the clock first appears.
        fromPts = Glyphs.glyph((digit + 4) % 10);
        toHole = Glyphs.holeOf(digit);
        fromHole = Glyphs.holeOf((digit + 4) % 10);
        ready = true;
        morph = 0;
        rebuild();
        rebuildHole();
        if (active)
            runMorph(introDelay);
    }

    onActiveChanged: {
        if (active && ready)
            runMorph(introDelay);
    }

    SequentialAnimation {
        id: jiggle

        PauseAnimation { id: pauseJiggle; duration: 0 }
        ParallelAnimation {
            SequentialAnimation {
                NumberAnimation { target: root; property: "wobble"; to: -7 * root.wiggleSign; duration: 90; easing.type: Easing.OutQuad }
                NumberAnimation { target: root; property: "wobble"; to: 5 * root.wiggleSign; duration: 120; easing.type: Easing.InOutQuad }
                NumberAnimation { target: root; property: "wobble"; to: -3 * root.wiggleSign; duration: 110; easing.type: Easing.InOutQuad }
                NumberAnimation { target: root; property: "wobble"; to: 1.5 * root.wiggleSign; duration: 100; easing.type: Easing.InOutQuad }
                NumberAnimation { target: root; property: "wobble"; to: 0; duration: 140; easing.type: Easing.OutQuad }
            }
            SequentialAnimation {
                NumberAnimation { target: root; property: "squash"; to: 0.07; duration: 90; easing.type: Easing.OutQuad }
                NumberAnimation { target: root; property: "squash"; to: -0.03; duration: 150; easing.type: Easing.InOutQuad }
                NumberAnimation { target: root; property: "squash"; to: 0; duration: 320; easing.type: Easing.OutElastic }
            }
        }
    }

    SequentialAnimation {
        id: anim

        PauseAnimation { id: pause; duration: 0 }
        NumberAnimation {
            target: root
            property: "morph"
            from: 0
            to: 1
            duration: 760
            easing.type: Easing.OutBack
            easing.overshoot: 1.15
        }
    }

    Shape {
        anchors.fill: parent

        ShapePath {
            fillColor: "transparent"
            strokeColor: root.ringColor
            strokeWidth: (Glyphs.STROKE + 2 * (Glyphs.LINE + Glyphs.RING)) * root.unit
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin

            PathPolyline { id: polyRing }
        }

        ShapePath {
            fillColor: "transparent"
            strokeColor: root.lineColor
            strokeWidth: (Glyphs.STROKE + 2 * Glyphs.LINE) * root.unit
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin

            PathPolyline { id: polyLine }
        }

        ShapePath {
            fillColor: "transparent"
            strokeColor: root.fillColor
            strokeWidth: Glyphs.STROKE * root.unit
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin

            PathPolyline { id: polyFill }
        }
    }

    // the window in the 4: ring colour inside a thin dark outline, like the counters of 0, 6, 8 and 9
    Item {
        id: hole
        x: root.pad + Glyphs.fourHole().cx * root.unit
        y: root.pad + Glyphs.fourHole().cy * root.unit
        scale: root.holeWeight
        visible: root.holeWeight > 0.02

        Shape {
            width: 2
            height: 2

            ShapePath {
                fillColor: root.ringColor
                strokeColor: root.lineColor
                strokeWidth: Glyphs.LINE * root.unit
                joinStyle: ShapePath.RoundJoin

                PathPolyline { path: root.holePath }
            }
        }
    }
}

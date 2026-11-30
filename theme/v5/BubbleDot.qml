// GENERATED from ../v6 by tools/make_v5.py - edit the v6 file and regenerate, do not edit this one.
import QtQuick 2.15
import QtQuick.Shapes 1.15
import "../MorphShapes.js" as MS

// One password character. It pops in as a circle that morphs into a Material-style shape, and
// whenever the shapeIndex it is given changes (the field does that on every key press) it
// morphs smoothly into the new shape. Each transition continues from whatever is on screen,
// so fast typing never makes it jump. At rest nothing is animating.
Item {
    id: root

    property color color: "white"
    property int shapeIndex: 0
    property real size: 16
    property bool live: true          // false while scrolled out of the field: jump to the new shape, no animation

    width: size
    height: size

    property var fromR: []
    property var toR: []
    property real phase: 1
    property bool ready: false

    layer.enabled: true
    layer.samples: 4
    layer.smooth: true

    function rebuild() {
        if (!ready)
            return;
        var flat = MS.points(MS.blendRadii(fromR, toR, phase), size / 2, size / 2, size / 2, 0);
        var arr = new Array(flat.length / 2);
        for (var i = 0; i < arr.length; i++)
            arr[i] = Qt.point(flat[i * 2], flat[i * 2 + 1]);
        poly.path = arr;
    }

    onPhaseChanged: rebuild()

    onShapeIndexChanged: {
        if (!ready)
            return;
        fromR = MS.blendRadii(fromR, toR, phase);
        toR = MS.radii(shapeIndex);
        if (live) {
            morph.restart();
        } else {
            morph.stop();
            fromR = toR;
            phase = 1;
            rebuild();
        }
    }

    Component.onCompleted: {
        fromR = MS.radii(0);              // starts as a circle ...
        toR = MS.radii(shapeIndex);       // ... and becomes its shape while popping in
        ready = true;
        morph.restart();
    }

    NumberAnimation {
        id: morph
        target: root
        property: "phase"
        from: 0
        to: 1
        duration: 460
        easing.type: Easing.OutBack
        easing.overshoot: 1.6
    }

    NumberAnimation on scale {
        from: 0
        to: 1
        duration: 400
        easing.type: Easing.OutBack
        easing.overshoot: 2.6
    }

    Shape {
        anchors.fill: parent

        ShapePath {
            fillColor: root.color
            strokeColor: "transparent"
            strokeWidth: -1

            PathPolyline { id: poly }
        }
    }
}

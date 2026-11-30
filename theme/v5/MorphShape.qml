// GENERATED from ../v6 by tools/make_v5.py - edit the v6 file and regenerate, do not edit this one.
import QtQuick 2.15
import QtQuick.Shapes 1.15
import "../MorphShapes.js" as MS

// The profile container. It never stops: it morphs from one Material-style shape
// to the next, holds for a beat, and goes on forever. Each transition uses an
// overshooting ease so the corners settle like a spring, and the shape turns a
// little further with every step.
Item {
    id: root

    property color color: "white"
    property bool running: true
    property int holdMs: 900          // rest between two shapes; the scene is idle then, which saves CPU/GPU

    property int fromIdx: 0
    property int toIdx: 1
    property real phase: 0            // 0..1 within one transition (slightly more during overshoot)
    property real spinBase: 0
    property real spinStep: 0
    property bool _hold: false

    layer.enabled: true
    layer.samples: 4
    layer.smooth: true

    function rebuild() {
        if (_hold || width <= 0)
            return;
        var flat = MS.polygon(fromIdx, toIdx, phase, Math.min(width, height) / 2, width / 2, height / 2, spinBase + spinStep);
        var arr = new Array(flat.length / 2);
        for (var i = 0; i < arr.length; i++)
            arr[i] = Qt.point(flat[i * 2], flat[i * 2 + 1]);
        poly.path = arr;
    }

    function advance() {
        _hold = true;
        fromIdx = toIdx;
        toIdx = (toIdx + 1) % MS.count();
        spinBase += 0.55;
        spinStep = 0;
        phase = 0;
        _hold = false;
        rebuild();
    }

    onPhaseChanged: rebuild()
    onSpinStepChanged: rebuild()
    onWidthChanged: rebuild()
    onHeightChanged: rebuild()
    Component.onCompleted: rebuild()

    SequentialAnimation {
        running: root.running && root.width > 0
        loops: Animation.Infinite

        ParallelAnimation {
            NumberAnimation {
                target: root
                property: "phase"
                from: 0
                to: 1
                duration: 1900
                easing.type: Easing.OutBack
                easing.overshoot: 1.2
            }
            NumberAnimation {
                target: root
                property: "spinStep"
                from: 0
                to: 0.55
                duration: 1900
                easing.type: Easing.InOutSine
            }
        }
        PauseAnimation { duration: root.holdMs }
        ScriptAction { script: root.advance() }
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

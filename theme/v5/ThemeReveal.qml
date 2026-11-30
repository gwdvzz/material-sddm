// GENERATED from ../v6 by tools/make_v5.py - edit the v6 file and regenerate, do not edit this one.
import QtQuick 2.15

// Telegram-style day/night switch. start() freezes the current look in a snapshot, tells Main to switch
// the scheme underneath, then grows a circular hole in the snapshot from the button outwards, so the
// new scheme is revealed inside an expanding circle. The snapshot is only drawn while this runs.
Item {
    id: root

    property Item target                  // what to capture: everything except this overlay and the button
    property real cx: 0
    property real cy: 0
    property real radius: 0
    property real farthest: 0
    property bool running: false

    signal switchNow()                    // the old look is captured: change the scheme now
    signal finished()

    visible: running

    function start(x, y, far) {
        if (running)
            return;
        cx = x;
        cy = y;
        farthest = far;
        radius = 0;
        snap.scheduleUpdate();            // capture the OLD look
        running = true;
        settle.restart();
    }

    // two frames for the capture to land before the scheme changes underneath
    Timer {
        id: settle
        interval: 48
        onTriggered: {
            root.switchNow();
            grow.restart();
        }
    }

    NumberAnimation {
        id: grow
        target: root
        property: "radius"
        from: 0
        to: root.farthest
        duration: 850
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [0.3, 0.0, 0.1, 1.0, 1.0, 1.0]
        onFinished: {
            root.running = false;
            root.finished();
        }
    }

    ShaderEffectSource {
        id: snap
        anchors.fill: parent
        sourceItem: root.target
        live: false
        hideSource: false
        visible: false
    }

    // Qt 5: a ShaderEffect draws the old look everywhere outside the growing circle.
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

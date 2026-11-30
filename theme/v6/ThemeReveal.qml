import QtQuick 2.15
import QtQuick.Effects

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

    // the hole: opaque inside the circle
    Item {
        id: holeMask
        anchors.fill: parent
        visible: false
        layer.enabled: true

        Rectangle {
            x: root.cx - root.radius
            y: root.cy - root.radius
            width: root.radius * 2
            height: width
            radius: width / 2
            color: "black"
        }
    }

    MultiEffect {
        anchors.fill: parent
        source: snap
        maskEnabled: true
        maskSource: holeMask
        maskInverted: true
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1.0
    }
}

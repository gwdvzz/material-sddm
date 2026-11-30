// GENERATED from ../v6 by tools/make_v5.py - edit the v6 file and regenerate, do not edit this one.
import QtQuick 2.15

// Icon button for the toolbar above the avatar (day/night, power). Material 3 Expressive behaviour:
// the shape is a pill at rest, turns squarer while pressed, and the button gets wider while it is
// pressed (the neighbour in the group gives way through `squeeze`). When iconName changes, the old
// icon spins away and the new one spins in.
FocusScope {
    id: root

    property var theme
    property real u: 1
    property string iconName: ""
    property bool selected: false              // e.g. the power menu is open: filled, squarer
    property bool pressedNeighbour: false      // the other button of the group is being pressed
    readonly property bool pressed: mouse.pressed

    signal activated()

    readonly property real baseWidth: 60 * u
    width: pressed ? baseWidth * 1.16 : (pressedNeighbour ? baseWidth * 0.9 : baseWidth)
    height: 52 * u
    activeFocusOnTab: true

    Behavior on width { SpringAnimation { spring: 5.5; damping: 0.38; epsilon: 0.1 } }

    Keys.onPressed: function (event) {
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
            root.activated();
            event.accepted = true;
        }
    }

    property bool frontIsA: true
    property bool ready: false

    Component.onCompleted: {
        iconA.name = iconName;
        ready = true;
    }

    onIconNameChanged: {
        if (!ready || iconName === (frontIsA ? iconA.name : iconB.name))
            return;
        swapToA.stop();
        swapToB.stop();
        if (frontIsA) {
            iconB.name = iconName;
            swapToB.start();
        } else {
            iconA.name = iconName;
            swapToA.start();
        }
        frontIsA = !frontIsA;
    }

    Rectangle {
        id: face
        anchors.fill: parent
        radius: root.pressed ? height * 0.28 : (root.selected ? height * 0.34 : height / 2)
        color: root.selected ? root.theme.primary : root.theme.secondaryContainer
        scale: root.pressed ? 0.96 : 1

        Behavior on radius { SpringAnimation { spring: 5; damping: 0.3; epsilon: 0.2 } }
        Behavior on color { ColorAnimation { duration: 250 } }
        Behavior on scale { SpringAnimation { spring: 6; damping: 0.35; epsilon: 0.002 } }

        // state layer
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: root.selected ? root.theme.fgPrimary : root.theme.fgSecondaryContainer
            opacity: root.pressed ? 0.12 : ((mouse.containsMouse || root.activeFocus) ? 0.08 : 0)
            Behavior on opacity { NumberAnimation { duration: 100 } }
        }

        Item {
            anchors.centerIn: parent
            width: 26 * root.u
            height: width

            Icon {
                id: iconA
                anchors.centerIn: parent
                size: parent.width
                name: ""
                color: root.selected ? root.theme.fgPrimary : root.theme.fgSecondaryContainer
                opacity: 1
            }
            Icon {
                id: iconB
                anchors.centerIn: parent
                size: parent.width
                name: ""
                color: root.selected ? root.theme.fgPrimary : root.theme.fgSecondaryContainer
                opacity: 0
                scale: 0.4
                rotation: 120
            }
        }

        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.activated()
        }
    }

    // A -> B and B -> A: the outgoing icon turns away while shrinking, the incoming one springs in
    ParallelAnimation {
        id: swapToB
        NumberAnimation { target: iconA; property: "opacity"; to: 0; duration: 200 }
        NumberAnimation { target: iconA; property: "rotation"; to: -120; duration: 320; easing.type: Easing.InCubic }
        NumberAnimation { target: iconA; property: "scale"; to: 0.4; duration: 320 }
        NumberAnimation { target: iconB; property: "opacity"; to: 1; duration: 240 }
        NumberAnimation { target: iconB; property: "rotation"; from: 120; to: 0; duration: 520; easing.type: Easing.OutBack; easing.overshoot: 1.6 }
        NumberAnimation { target: iconB; property: "scale"; from: 0.4; to: 1; duration: 520; easing.type: Easing.OutBack; easing.overshoot: 1.8 }
    }
    ParallelAnimation {
        id: swapToA
        NumberAnimation { target: iconB; property: "opacity"; to: 0; duration: 200 }
        NumberAnimation { target: iconB; property: "rotation"; to: -120; duration: 320; easing.type: Easing.InCubic }
        NumberAnimation { target: iconB; property: "scale"; to: 0.4; duration: 320 }
        NumberAnimation { target: iconA; property: "opacity"; to: 1; duration: 240 }
        NumberAnimation { target: iconA; property: "rotation"; from: 120; to: 0; duration: 520; easing.type: Easing.OutBack; easing.overshoot: 1.6 }
        NumberAnimation { target: iconA; property: "scale"; from: 0.4; to: 1; duration: 520; easing.type: Easing.OutBack; easing.overshoot: 1.8 }
    }
}

// GENERATED from ../v6 by tools/make_v5.py - edit the v6 file and regenerate, do not edit this one.
import QtQuick 2.15

// A label whose value changes with a small out/in transition. The very first
// value is shown immediately; only later changes animate.
Item {
    id: root

    property string value: ""
    property color color: "white"
    property string family: ""
    property real pixelSize: 14
    property int weight: Font.Normal
    property real letterSpacing: 0
    property int horizontalAlignment: Text.AlignLeft
    property real shift: 8

    implicitWidth: label.implicitWidth
    implicitHeight: label.implicitHeight

    property string shown: ""
    property bool primed: false

    onValueChanged: {
        if (!primed) {
            shown = value;
            primed = true;
            return;
        }
        if (value !== shown)
            swap.restart();
    }

    Component.onCompleted: {
        if (!primed) {
            shown = value;
            primed = true;
        }
    }

    Text {
        id: label
        width: root.width
        text: root.shown
        color: root.color
        font.family: root.family
        font.pixelSize: root.pixelSize
        font.weight: root.weight
        font.letterSpacing: root.letterSpacing
        horizontalAlignment: root.horizontalAlignment
        elide: Text.ElideRight
        maximumLineCount: 1
        transform: Translate { id: lift }
    }

    SequentialAnimation {
        id: swap

        ParallelAnimation {
            NumberAnimation { target: label; property: "opacity"; to: 0; duration: 90 }
            NumberAnimation { target: lift; property: "y"; to: -root.shift; duration: 90 }
        }
        ScriptAction {
            script: {
                root.shown = root.value;
                lift.y = root.shift;
            }
        }
        ParallelAnimation {
            NumberAnimation { target: label; property: "opacity"; to: 1; duration: 160 }
            NumberAnimation { target: lift; property: "y"; to: 0; duration: 380; easing.type: Easing.OutBack; easing.overshoot: 1.8 }
        }
    }
}

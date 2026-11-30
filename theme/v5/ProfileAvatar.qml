// GENERATED from ../v6 by tools/make_v5.py - edit the v6 file and regenerate, do not edit this one.
import QtQuick 2.15

// Profile area: a container that morphs through Material shapes forever, with the
// avatar disk fixed at its centre. Switching account shrinks the disk, swaps the
// picture, and springs it back.
Item {
    id: root

    property var theme
    property real size: 128
    property string userId: ""           // login name; a change triggers the swap animation
    property string displayName: ""
    property url iconSource: ""

    property url shownIcon: ""
    property string shownName: ""
    property bool primed: false

    width: size
    height: size

    onUserIdChanged: {
        if (!primed)
            return;
        if (lastSettledId === "") {
            // first population of the model: show it, no animation
            lastSettledId = userId;
            shownIcon = iconSource;
            shownName = displayName;
            return;
        }
        swap.restart();
    }

    Component.onCompleted: {
        shownIcon = iconSource;
        shownName = displayName;
        lastSettledId = userId;
        primed = true;
    }

    // If the picture or name arrives after the first paint (model still filling), take it without animating.
    onIconSourceChanged: {
        if (!swap.running && userId === lastSettledId)
            shownIcon = iconSource;
    }
    onDisplayNameChanged: {
        if (!swap.running && userId === lastSettledId)
            shownName = displayName;
    }
    property string lastSettledId: ""

    MorphShape {
        anchors.fill: parent
        color: root.theme.primaryContainer
    }

    Item {
        id: disk
        anchors.centerIn: parent
        width: root.size * 0.60
        height: width

        property real pop: 1
        scale: pop

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: root.theme.primary
            visible: !photoLoader.photoReady

            Text {
                anchors.centerIn: parent
                text: root.shownName.length > 0 ? root.shownName.charAt(0).toUpperCase() : ""
                color: root.theme.fgPrimary
                font.family: root.theme.fontFamily
                font.pixelSize: parent.width * 0.44
                font.weight: Font.DemiBold
            }
        }

        Loader {
            id: photoLoader
            anchors.fill: parent
            source: "AvatarMasked.qml"
            active: root.shownIcon.toString() !== ""

            readonly property bool photoReady: status === Loader.Ready && item !== null && item.ready

            onLoaded: item.source = Qt.binding(function () { return root.shownIcon; })
            onStatusChanged: {
                if (status === Loader.Error)
                    console.warn("pixel-bubble: avatar mask unavailable (QtQuick.Effects missing?) - showing initials");
            }
        }
    }

    SequentialAnimation {
        id: swap

        ParallelAnimation {
            NumberAnimation { target: disk; property: "pop"; to: 0.72; duration: 120; easing.type: Easing.InCubic }
            NumberAnimation { target: disk; property: "opacity"; to: 0; duration: 120 }
        }
        ScriptAction {
            script: {
                root.shownIcon = root.iconSource;
                root.shownName = root.displayName;
                root.lastSettledId = root.userId;
            }
        }
        ParallelAnimation {
            NumberAnimation { target: disk; property: "opacity"; to: 1; duration: 160 }
            NumberAnimation { target: disk; property: "pop"; to: 1; duration: 520; easing.type: Easing.OutBack; easing.overshoot: 2.4 }
        }
    }
}

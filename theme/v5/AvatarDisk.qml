// GENERATED from ../v6 by tools/make_v5.py - edit the v6 file and regenerate, do not edit this one.
import QtQuick 2.15

// A small round avatar: the user's picture clipped to a circle, or the first letter on a coloured
// disc when there is no picture. Used in the account selector (header badge and list tiles).
Item {
    id: root

    property url source: ""
    property string name: ""
    property string family: ""
    property color background: "gray"
    property color foreground: "white"
    property real size: 34

    width: size
    height: size

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: root.background
        visible: !photoLoader.photoReady

        Text {
            anchors.centerIn: parent
            text: root.name.length > 0 ? root.name.charAt(0).toUpperCase() : ""
            color: root.foreground
            font.family: root.family
            font.pixelSize: parent.width * 0.46
            font.weight: Font.DemiBold
        }
    }

    Loader {
        id: photoLoader
        anchors.fill: parent
        source: "AvatarMasked.qml"
        active: root.source.toString() !== ""

        readonly property bool photoReady: status === Loader.Ready && item !== null && item.ready

        onLoaded: item.source = Qt.binding(function () { return root.source; })
    }
}

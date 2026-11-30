import QtQuick 2.15
import QtQuick.Effects

// Avatar photo clipped to a circle. The mask never changes, so the effect is
// cheap: it re-renders only when the photo itself changes.
Item {
    id: root

    property url source
    readonly property bool ready: photo.status === Image.Ready

    Image {
        id: photo
        anchors.fill: parent
        source: root.source
        sourceSize: Qt.size(256, 256)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        smooth: true
        mipmap: true
        visible: false

        onStatusChanged: {
            if (status === Image.Error)
                console.warn("pixel-bubble: avatar picture could not be loaded from " + source);
            else if (status === Image.Ready)
                console.log("pixel-bubble: avatar picture loaded");
        }
    }

    Item {
        id: maskItem
        anchors.fill: parent
        visible: false
        layer.enabled: true

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: "black"
        }
    }

    MultiEffect {
        anchors.fill: parent
        source: photo
        maskEnabled: true
        maskSource: maskItem
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1.0
        visible: root.ready
    }
}

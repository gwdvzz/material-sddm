// GENERATED from ../v6 by tools/make_v5.py - edit the v6 file and regenerate, do not edit this one.
import QtQuick 2.15
import QtQuick.Shapes 1.15

// A rounded rectangle with four independent corner radii (QML's Rectangle has one). Material 3
// Expressive "segmented lists" need exactly this: the first item of a group has large radii on top and
// small ones below, the last the other way round, and the selected item turns into a full pill.
Item {
    id: root

    property color color: "white"
    property real rTL: 8
    property real rTR: 8
    property real rBR: 8
    property real rBL: 8

    function clampRadius(r) {
        return Math.max(0.01, Math.min(r, Math.min(width, height) / 2));
    }

    readonly property string outline: {
        var w = width, h = height;
        var a = clampRadius(rTL), b = clampRadius(rTR), c = clampRadius(rBR), e = clampRadius(rBL);
        return "M " + a + " 0 L " + (w - b) + " 0 A " + b + " " + b + " 0 0 1 " + w + " " + b
             + " L " + w + " " + (h - c) + " A " + c + " " + c + " 0 0 1 " + (w - c) + " " + h
             + " L " + e + " " + h + " A " + e + " " + e + " 0 0 1 0 " + (h - e)
             + " L 0 " + a + " A " + a + " " + a + " 0 0 1 " + a + " 0 Z";
    }

    layer.enabled: true
    layer.samples: 4
    layer.smooth: true

    Shape {
        anchors.fill: parent

        ShapePath {
            fillColor: root.color
            strokeColor: "transparent"
            strokeWidth: -1

            PathSvg { path: root.outline }
        }
    }
}

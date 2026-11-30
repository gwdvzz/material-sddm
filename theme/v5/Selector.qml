// GENERATED from ../v6 by tools/make_v5.py - edit the v6 file and regenerate, do not edit this one.
import QtQuick 2.15

// Selector for accounts and sessions, bound to SDDM's real models. Material 3 Expressive treatment:
//  * the header is a tonal pill (secondary or tertiary container) with a strongly coloured badge,
//  * the options open below it as a SEGMENTED LIST: separate tiles with small gaps, large radii on the
//    outer corners of the group and small ones between tiles, and the selected tile is a full pill in
//    the accent colour,
//  * everything springs (open/close, shape of the selected tile, press states).
// A model with a single entry is shown as a plain, non-interactive row.
FocusScope {
    id: root

    property var theme
    property real u: 1
    property string iconName: "person"
    property string title: ""
    property string valueText: ""
    property var listModel: null
    property string textRole: "name"
    property string altRole: ""            // used when textRole is empty for an entry
    property int currentIndex: 0
    property int itemCount: 0
    property int maxRows: 4
    property string tone: "secondary"      // "secondary" | "tertiary"
    property bool showAvatars: false       // accounts: show each user's picture instead of a generic icon
    property string avatarRole: "icon"
    property url currentAvatar: ""
    property string currentLabel: ""
    property bool open: false

    readonly property bool tertiary: tone === "tertiary"
    readonly property color tint: tertiary ? theme.tertiaryContainer : theme.secondaryContainer
    readonly property color fgTint: tertiary ? theme.fgTertiaryContainer : theme.fgSecondaryContainer
    readonly property color accent: tertiary ? theme.tertiary : theme.secondary
    readonly property color fgAccent: tertiary ? theme.fgTertiary : theme.fgSecondary

    readonly property bool interactive: itemCount > 1
    readonly property real headH: 58 * u
    readonly property real rowH: 50 * u
    readonly property real tileGap: 3 * u
    readonly property real groupGap: 6 * u
    readonly property int rows: Math.max(1, Math.min(itemCount, maxRows))
    readonly property real listH: rows * rowH + (rows - 1) * tileGap
    property real revealed: open ? 1 : 0       // spring: drives the height of the group (and so the card)
    property real shown: open ? 1 : 0          // plain ease: drives the fade of the tiles
    property int kbIndex: 0

    signal picked(int index)

    function close() { open = false; }
    function toggle() {
        if (!interactive)
            return;
        if (!open)
            kbIndex = Math.max(0, currentIndex);
        open = !open;
    }

    implicitWidth: 320 * u
    height: headH + (listH + groupGap) * Math.max(0, revealed)
    implicitHeight: height
    activeFocusOnTab: true

    Behavior on revealed { SpringAnimation { spring: 3.4; damping: 0.36; epsilon: 0.004 } }
    Behavior on shown { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

    Keys.onPressed: function (event) {
        if (!interactive)
            return;
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
            if (open) {
                root.picked(kbIndex);
                open = false;
            } else {
                toggle();
            }
            event.accepted = true;
        } else if (event.key === Qt.Key_Escape) {
            if (open) {
                open = false;
                event.accepted = true;
            }
        } else if (event.key === Qt.Key_Down) {
            if (!open)
                toggle();
            else
                kbIndex = Math.min(itemCount - 1, kbIndex + 1);
            list.positionViewAtIndex(kbIndex, ListView.Contain);
            event.accepted = true;
        } else if (event.key === Qt.Key_Up) {
            if (!open)
                toggle();
            else
                kbIndex = Math.max(0, kbIndex - 1);
            list.positionViewAtIndex(kbIndex, ListView.Contain);
            event.accepted = true;
        }
    }

    // ---- header --------------------------------------------------------------------------------
    Rectangle {
        id: head
        width: parent.width
        height: root.headH
        radius: root.open ? 22 * root.u : height / 2
        color: root.tint
        scale: headMouse.pressed ? 0.985 : 1

        Behavior on radius { SpringAnimation { spring: root.theme.spring; damping: root.theme.springDamping; epsilon: 0.25 } }
        Behavior on color { ColorAnimation { duration: root.theme.durMedium } }
        Behavior on scale { SpringAnimation { spring: 6; damping: 0.4; epsilon: 0.002 } }

        // keyboard focus ring (Material: a 2dp outer ring in the accent colour)
        Rectangle {
            anchors.fill: parent
            anchors.margins: -3 * root.u
            radius: parent.radius + 3 * root.u
            color: "transparent"
            border.width: 2 * root.u
            border.color: root.accent
            opacity: root.activeFocus ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: root.theme.durShort } }
        }

        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: root.fgTint
            opacity: root.interactive && headMouse.containsMouse ? 0.08 : 0
            Behavior on opacity { NumberAnimation { duration: root.theme.durShort } }
        }

        // badge: the accent colour, and a shape that relaxes from circle to squircle when open
        Rectangle {
            id: badge
            x: 9 * root.u
            anchors.verticalCenter: parent.verticalCenter
            width: 40 * root.u
            height: width
            radius: root.open ? width * 0.3 : width / 2
            color: root.accent
            Behavior on radius { SpringAnimation { spring: 5; damping: 0.3; epsilon: 0.2 } }

            Icon {
                anchors.centerIn: parent
                visible: !root.showAvatars
                name: root.iconName
                size: 22 * root.u
                color: root.fgAccent
            }
            // the picture sits inside the coloured badge, which acts as a ring around it
            AvatarDisk {
                anchors.centerIn: parent
                visible: root.showAvatars
                size: parent.width - 7 * root.u
                source: root.currentAvatar
                name: root.currentLabel
                family: root.theme.fontFamily
                background: root.fgAccent
                foreground: root.accent
            }
        }

        Column {
            anchors.left: badge.right
            anchors.leftMargin: 14 * root.u
            anchors.right: chevron.left
            anchors.rightMargin: 8 * root.u
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1 * root.u

            Text {
                width: parent.width
                text: root.title
                color: root.fgTint
                opacity: 0.78
                font.family: root.theme.fontFamily
                font.pixelSize: 12 * root.u
                font.weight: Font.Medium
                font.letterSpacing: 0.5 * root.u
                elide: Text.ElideRight
            }
            SwapText {
                width: parent.width
                value: root.valueText
                color: root.fgTint
                family: root.theme.fontFamily
                pixelSize: 17 * root.u
                weight: Font.DemiBold
            }
        }

        Icon {
            id: chevron
            anchors.right: parent.right
            anchors.rightMargin: 16 * root.u
            anchors.verticalCenter: parent.verticalCenter
            name: "chevron"
            size: 22 * root.u
            color: root.fgTint
            visible: root.interactive
            rotation: 180 * Math.max(0, Math.min(1, root.revealed))
        }

        MouseArea {
            id: headMouse
            anchors.fill: parent
            hoverEnabled: true
            enabled: root.interactive
            cursorShape: root.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: {
                root.forceActiveFocus();
                root.toggle();
            }
        }
    }

    // ---- options: a segmented list ---------------------------------------------------------------
    // The tiles live inside a box that is exactly as tall as the opened part of the group. The card
    // behind the selector grows with the same number, so a tile can never be visible outside the card:
    // the card and the tiles open together, the tiles fading in as the edge passes them.
    Item {
        id: listClip
        y: root.headH
        width: parent.width
        height: Math.max(0, (root.listH + root.groupGap) * root.revealed)
        clip: true
        visible: root.revealed > 0.01

        ListView {
            id: list
            y: root.groupGap
            width: parent.width
            height: root.listH
            spacing: root.tileGap
            clip: root.itemCount > root.maxRows
            model: root.listModel
            interactive: root.itemCount > root.maxRows
            boundsBehavior: Flickable.StopAtBounds

            delegate: Item {
                id: tile

                readonly property string label: {
                    var v = model[root.textRole];
                    if ((v === undefined || v === "") && root.altRole !== "")
                        v = model[root.altRole];
                    return v === undefined ? "" : String(v);
                }
                readonly property bool selected: index === root.currentIndex
                readonly property bool focused: root.open && index === root.kbIndex
                readonly property url avatar: {
                    if (!root.showAvatars)
                        return "";
                    var v = model[root.avatarRole];
                    if (v === undefined || v === null)
                        return "";
                    var path = String(v);
                    if (path !== "" && path.indexOf("/") === 0)
                        path = "file://" + path;
                    return path;
                }
                readonly property bool first: index === 0
                readonly property bool last: index === root.itemCount - 1
                readonly property real big: 24 * root.u
                readonly property real small: 6 * root.u
                readonly property real pill: height / 2

                // fade + slide follow the single `shown` value, staggered per row (no animation per tile)
                readonly property real prog: Math.max(0, Math.min(1, (root.shown - Math.min(index, root.rows - 1) * 0.07) / 0.55))

                width: list.width
                height: root.rowH
                opacity: prog
                transform: Translate { y: (1 - tile.prog) * -8 * root.u }

                SegmentRect {
                    id: shape
                    anchors.fill: parent
                    color: tile.selected ? root.accent : root.theme.surfaceContainerHighest
                    readonly property bool round: tile.selected || tap.pressed
                    rTL: round ? tile.pill : (tile.first ? tile.big : tile.small)
                    rTR: round ? tile.pill : (tile.first ? tile.big : tile.small)
                    rBL: round ? tile.pill : (tile.last ? tile.big : tile.small)
                    rBR: round ? tile.pill : (tile.last ? tile.big : tile.small)

                    Behavior on color { ColorAnimation { duration: root.theme.durMedium } }
                    Behavior on rTL { SpringAnimation { spring: 5; damping: 0.32; epsilon: 0.2 } }
                    Behavior on rTR { SpringAnimation { spring: 5; damping: 0.32; epsilon: 0.2 } }
                    Behavior on rBL { SpringAnimation { spring: 5; damping: 0.32; epsilon: 0.2 } }
                    Behavior on rBR { SpringAnimation { spring: 5; damping: 0.32; epsilon: 0.2 } }
                }

                Rectangle {
                    anchors.fill: parent
                    radius: tile.small * 2
                    color: tile.selected ? root.fgAccent : root.theme.fgSurface
                    opacity: tap.pressed ? 0.12 : ((tap.containsMouse || tile.focused) ? 0.08 : 0)
                    Behavior on opacity { NumberAnimation { duration: 90 } }
                }

                AvatarDisk {
                    id: tileAvatar
                    visible: root.showAvatars
                    x: 9 * root.u
                    anchors.verticalCenter: parent.verticalCenter
                    size: 36 * root.u
                    source: tile.avatar
                    name: tile.label
                    family: root.theme.fontFamily
                    background: tile.selected ? root.fgAccent : root.accent
                    foreground: tile.selected ? root.accent : root.fgAccent
                }

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: (root.showAvatars ? 56 : 20) * root.u
                    anchors.right: tick.left
                    anchors.rightMargin: 8 * root.u
                    anchors.verticalCenter: parent.verticalCenter
                    text: tile.label
                    color: tile.selected ? root.fgAccent : root.theme.fgSurface
                    font.family: root.theme.fontFamily
                    font.pixelSize: 16 * root.u
                    font.weight: tile.selected ? Font.DemiBold : Font.Normal
                    elide: Text.ElideRight
                }

                Icon {
                    id: tick
                    anchors.right: parent.right
                    anchors.rightMargin: 18 * root.u
                    anchors.verticalCenter: parent.verticalCenter
                    name: "check"
                    size: 22 * root.u
                    color: root.fgAccent
                    opacity: tile.selected ? 1 : 0
                    scale: tile.selected ? 1 : 0.4
                    Behavior on opacity { NumberAnimation { duration: root.theme.durMedium } }
                    Behavior on scale { SpringAnimation { spring: 5; damping: 0.35; epsilon: 0.002 } }
                }

                MouseArea {
                    id: tap
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.picked(index);
                        root.open = false;
                    }
                }
            }
        }
    }
}

// GENERATED from ../v6 by tools/make_v5.py - edit the v6 file and regenerate, do not edit this one.
import QtQuick 2.15

// Power menu, opened from the power button. Three tonal, segmented rows: Sleep, Restart, Shut down.
// Sleep happens at once; Restart and Shut down ask for a second press, which runs out after three
// seconds (a thin bar shows the time left). Actions that SDDM says are not available are dimmed.
// (In SDDM's preview/test mode no action is available, because there is no daemon to ask.)
Item {
    id: root

    property var theme
    property real u: 1
    property bool open: false
    property string armed: ""                 // id of the row waiting for its confirming press

    readonly property real rowHeight: 58 * u
    readonly property real gap: 3 * u
    width: 252 * u
    height: 3 * rowHeight + 2 * gap

    function close() { open = false; armed = ""; }

    function available(id) {
        try {
            if (id === "sleep") return !!sddm.canSuspend;
            if (id === "reboot") return !!sddm.canReboot;
            return !!sddm.canPowerOff;
        } catch (e) {
            return false;
        }
    }

    function run(id) {
        try {
            if (id === "sleep") sddm.suspend();
            else if (id === "reboot") sddm.reboot();
            else sddm.powerOff();
        } catch (e) {
            console.warn("pixel-bubble: power action failed: " + e);
        }
        close();
    }

    // ---- open / close: springs out of the power button (top right corner) ----------------------
    visible: opacity > 0.01
    opacity: open ? 1 : 0
    scale: open ? 1 : 0.82
    transformOrigin: Item.Top
    Behavior on opacity { NumberAnimation { duration: 140 } }
    Behavior on scale { SpringAnimation { spring: 4.2; damping: 0.34; epsilon: 0.002 } }

    Keys.onEscapePressed: root.close()

    Timer {
        id: expire
        interval: 3000
        onTriggered: root.armed = ""
    }

    Column {
        spacing: root.gap

        Repeater {
            model: [
                { "id": "sleep", "label": "Sleep", "icon": "sleep", "tone": "tertiary", "confirm": false },
                { "id": "reboot", "label": "Restart", "icon": "restart", "tone": "secondary", "confirm": true },
                { "id": "poweroff", "label": "Shut down", "icon": "power", "tone": "error", "confirm": true }
            ]

            delegate: Item {
                id: row

                readonly property bool can: root.available(modelData.id)
                readonly property bool isArmed: root.armed === modelData.id
                readonly property color tint: modelData.tone === "tertiary" ? root.theme.tertiaryContainer
                                              : (modelData.tone === "secondary" ? root.theme.secondaryContainer : root.theme.errorContainer)
                readonly property color fgTint: modelData.tone === "tertiary" ? root.theme.fgTertiaryContainer
                                                : (modelData.tone === "secondary" ? root.theme.fgSecondaryContainer : root.theme.fgErrorContainer)
                readonly property bool first: index === 0
                readonly property bool last: index === 2

                width: root.width
                height: root.rowHeight
                opacity: row.can ? 1 : 0.4

                // the armed row turns into a full pill, like a pressed M3 Expressive item
                readonly property real big: 26 * root.u
                readonly property real small: 6 * root.u
                readonly property real pill: height / 2

                SegmentRect {
                    id: bg
                    anchors.fill: parent
                    color: row.tint
                    rTL: row.isArmed || tap.pressed ? row.pill : (row.first ? row.big : row.small)
                    rTR: row.isArmed || tap.pressed ? row.pill : (row.first ? row.big : row.small)
                    rBL: row.isArmed || tap.pressed ? row.pill : (row.last ? row.big : row.small)
                    rBR: row.isArmed || tap.pressed ? row.pill : (row.last ? row.big : row.small)
                    Behavior on rTL { SpringAnimation { spring: 5; damping: 0.32; epsilon: 0.2 } }
                    Behavior on rTR { SpringAnimation { spring: 5; damping: 0.32; epsilon: 0.2 } }
                    Behavior on rBL { SpringAnimation { spring: 5; damping: 0.32; epsilon: 0.2 } }
                    Behavior on rBR { SpringAnimation { spring: 5; damping: 0.32; epsilon: 0.2 } }
                }

                Rectangle {
                    anchors.fill: parent
                    radius: 10 * root.u
                    color: row.fgTint
                    opacity: tap.containsMouse && row.can ? 0.08 : 0
                    Behavior on opacity { NumberAnimation { duration: 90 } }
                }

                Icon {
                    id: glyph
                    x: 20 * root.u
                    anchors.verticalCenter: parent.verticalCenter
                    size: 26 * root.u
                    name: modelData.icon
                    color: row.fgTint
                }

                Column {
                    anchors.left: glyph.right
                    anchors.leftMargin: 16 * root.u
                    anchors.right: parent.right
                    anchors.rightMargin: 16 * root.u
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 1 * root.u

                    Text {
                        width: parent.width
                        text: modelData.label
                        color: row.fgTint
                        font.family: root.theme.fontFamily
                        font.pixelSize: 17 * root.u
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }
                    Text {
                        width: parent.width
                        visible: row.isArmed || !row.can
                        text: row.isArmed ? "Press again to confirm" : "Not available here"
                        color: row.fgTint
                        opacity: 0.8
                        font.family: root.theme.fontFamily
                        font.pixelSize: 12 * root.u
                        elide: Text.ElideRight
                    }
                }

                // time left to confirm
                Rectangle {
                    visible: row.isArmed
                    anchors.left: parent.left
                    anchors.leftMargin: 22 * root.u
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 7 * root.u
                    height: 3 * root.u
                    radius: height / 2
                    color: row.fgTint
                    opacity: 0.55
                    width: 0

                    NumberAnimation on width {
                        running: row.isArmed
                        from: row.width - 44 * root.u
                        to: 0
                        duration: 3000
                    }
                }

                MouseArea {
                    id: tap
                    anchors.fill: parent
                    enabled: row.can
                    hoverEnabled: true
                    cursorShape: row.can ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: {
                        if (!modelData.confirm || row.isArmed) {
                            root.run(modelData.id);
                        } else {
                            root.armed = modelData.id;
                            expire.restart();
                        }
                    }
                }
            }
        }
    }
}

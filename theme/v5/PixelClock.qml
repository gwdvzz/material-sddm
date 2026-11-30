// GENERATED from ../v6 by tools/make_v5.py - edit the v6 file and regenerate, do not edit this one.
import QtQuick 2.15

// The signature clock: hours stacked over minutes in big bubble digits, with the
// weekday and date in a pill underneath.
Item {
    id: root

    property var theme
    property real u: 1
    property date now: new Date()
    property bool use24h: true
    property bool active: true               // the entrance and the digits' first animation wait for this
    property real glyphHeight: 300           // height of one digit in px

    readonly property real glyphWidth: glyphHeight * 0.625
    // Pixel's Bubble digits touch and overlap: each step is a bit less than a full digit.
    readonly property real stepX: glyphWidth * 0.92
    readonly property real stepY: glyphHeight * 0.90
    readonly property real digitsWidth: glyphWidth + stepX
    readonly property real digitsHeight: glyphHeight + stepY
    readonly property real pillGap: 26 * u

    readonly property int hoursValue: use24h ? now.getHours() : ((now.getHours() + 11) % 12) + 1
    readonly property int minutesValue: now.getMinutes()

    implicitWidth: Math.max(digitsWidth, pill.width)
    implicitHeight: digitsHeight + pillGap + pill.height
    width: implicitWidth
    height: implicitHeight

    // ---- entrance: one orchestrated moment, then only slow drift ----------
    property real enter: 0
    opacity: Math.min(1, enter * 1.6)
    scale: 0.92 + 0.08 * enter
    transformOrigin: Item.Center

    NumberAnimation on enter {
        running: root.active
        from: 0
        to: 1
        duration: 900
        easing.type: Easing.OutBack
        easing.overshoot: 1.1
    }

    // ---- idle drift (transform only, nothing is re-tessellated) -----------
    property real driftA: 0
    property real driftB: 0

    SequentialAnimation on driftA {
        loops: Animation.Infinite
        NumberAnimation { to: 1; duration: 3800; easing.type: Easing.InOutSine }
        NumberAnimation { to: -1; duration: 7600; easing.type: Easing.InOutSine }
        NumberAnimation { to: 0; duration: 3800; easing.type: Easing.InOutSine }
    }
    SequentialAnimation on driftB {
        loops: Animation.Infinite
        NumberAnimation { to: -1; duration: 4600; easing.type: Easing.InOutSine }
        NumberAnimation { to: 1; duration: 9200; easing.type: Easing.InOutSine }
        NumberAnimation { to: 0; duration: 4600; easing.type: Easing.InOutSine }
    }

    // ---- digits (later items sit on top, so the minutes overlap the hours) ---
    Item {
        id: hoursRow
        x: (root.width - root.digitsWidth) / 2 + root.driftB * root.glyphHeight * 0.006
        y: root.driftA * root.glyphHeight * 0.010
        width: root.digitsWidth
        height: root.glyphHeight

        BubbleDigit {
            id: dHour1
            x: -pad
            y: -pad
            active: root.active
            wiggleSign: 1
            glyphHeight: root.glyphHeight
            digit: Math.floor(root.hoursValue / 10)
            fillColor: root.theme.primary
            lineColor: root.theme.fgSurface
            ringColor: root.theme.surface
            introDelay: 0
        }
        BubbleDigit {
            id: dHour2
            x: root.stepX - pad
            y: -pad
            active: root.active
            wiggleSign: -1
            glyphHeight: root.glyphHeight
            digit: root.hoursValue % 10
            fillColor: root.theme.primaryContainer
            lineColor: root.theme.fgSurface
            ringColor: root.theme.surface
            introDelay: 70
        }
    }

    Item {
        id: minutesRow
        x: (root.width - root.digitsWidth) / 2 + root.driftA * root.glyphHeight * 0.006
        y: root.stepY + root.driftB * root.glyphHeight * 0.010
        width: root.digitsWidth
        height: root.glyphHeight

        BubbleDigit {
            id: dMin1
            x: -pad
            y: -pad
            active: root.active
            wiggleSign: -1
            glyphHeight: root.glyphHeight
            digit: Math.floor(root.minutesValue / 10)
            fillColor: root.theme.tertiaryContainer
            lineColor: root.theme.fgSurface
            ringColor: root.theme.surface
            introDelay: 140
        }
        BubbleDigit {
            id: dMin2
            x: root.stepX - pad
            y: -pad
            active: root.active
            wiggleSign: 1
            glyphHeight: root.glyphHeight
            digit: root.minutesValue % 10
            fillColor: root.theme.secondary
            lineColor: root.theme.fgSurface
            ringColor: root.theme.surface
            introDelay: 210
        }
    }

    // ---- hover / tap: every digit jiggles, one after the other -------------------------------
    function wiggleAll() {
        if (!active)
            return;
        dHour1.wiggle(0);
        dHour2.wiggle(55);
        dMin1.wiggle(110);
        dMin2.wiggle(165);
    }

    Item {
        x: (root.width - root.digitsWidth) / 2
        width: root.digitsWidth
        height: root.digitsHeight

        HoverHandler {
            onHoveredChanged: {
                if (hovered)
                    root.wiggleAll();
            }
        }
        TapHandler { onTapped: root.wiggleAll() }
    }

    // ---- date: two tonal blocks that touch like a split button -------------------------------------
    Row {
        id: pill
        x: (root.width - width) / 2
        y: root.digitsHeight + root.pillGap
        spacing: 3 * root.u

        Rectangle {
            height: 48 * root.u
            width: weekday.implicitWidth + 40 * root.u
            radius: height / 2
            color: root.theme.primaryContainer

            Text {
                id: weekday
                anchors.centerIn: parent
                text: Qt.formatDate(root.now, "dddd")
                color: root.theme.fgPrimaryContainer
                font.family: root.theme.fontFamily
                font.pixelSize: 20 * root.u
                font.weight: Font.Bold
                font.letterSpacing: 0.2 * root.u
            }
        }
        Rectangle {
            height: 48 * root.u
            width: dateLabel.implicitWidth + (root.use24h ? 36 : 82) * root.u
            radius: height / 2
            color: root.theme.surfaceContainerHigh

            Row {
                anchors.centerIn: parent
                spacing: 10 * root.u

                Text {
                    id: dateLabel
                    anchors.verticalCenter: parent.verticalCenter
                    text: Qt.formatDate(root.now, "MMMM d")
                    color: root.theme.fgSurface
                    font.family: root.theme.fontFamily
                    font.pixelSize: 20 * root.u
                    font.weight: Font.Medium
                }
                Rectangle {
                    visible: !root.use24h
                    anchors.verticalCenter: parent.verticalCenter
                    width: meridiem.implicitWidth + 16 * root.u
                    height: 26 * root.u
                    radius: height * 0.36
                    color: root.theme.tertiaryContainer

                    Text {
                        id: meridiem
                        anchors.centerIn: parent
                        text: root.now.getHours() < 12 ? "AM" : "PM"
                        color: root.theme.fgTertiaryContainer
                        font.family: root.theme.fontFamily
                        font.pixelSize: 13 * root.u
                        font.weight: Font.Bold
                    }
                }
            }
        }
    }
}

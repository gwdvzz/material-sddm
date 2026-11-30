// GENERATED from ../v6 by tools/make_v5.py - edit the v6 file and regenerate, do not edit this one.
import QtQuick 2.15
import "../MorphShapes.js" as MS

// Password input.
//
// Real input and masking: a genuine TextInput with echoMode Password owns the
// keyboard focus, IME, paste and the actual text. It is 1x1 px and transparent;
// what you see are bubble dots that mirror its length (one dot per character) and
// a caret that mirrors its cursor position. The dots are purely visual: they carry
// no text, and nothing here ever stores or logs the password. Every key press moves all dots on
// to their next Material shape (circle, cookie, clover, leaf, flower ...), the way Material's
// expressive PIN entry does.
FocusScope {
    id: root

    property var theme
    property real u: 1
    property bool busy: false
    property bool error: false
    property string errorText: ""
    property string label: "Password"
    property string busyLabel: "Signing in\u2026"

    signal submitted()
    signal edited()

    readonly property bool floated: activeFocus || input.length > 0 || busy || error
    readonly property int maxDots: 48
    property int generation: 0          // counts key presses; every change reshuffles the dot shapes

    implicitWidth: 320 * u
    implicitHeight: 60 * u
    activeFocusOnTab: true

    function focusInput() { input.forceActiveFocus(); }
    function takePassword() {
        var p = input.text;
        input.text = "";
        return p;
    }
    function clearField() { input.text = ""; }
    function shake() { shakeAnim.restart(); }

    // ---- shake on wrong password / empty submit --------------------------------
    property real shakeX: 0

    SequentialAnimation {
        id: shakeAnim
        NumberAnimation { target: root; property: "shakeX"; to: -11 * root.u; duration: 55; easing.type: Easing.OutQuad }
        NumberAnimation { target: root; property: "shakeX"; to: 9 * root.u; duration: 75; easing.type: Easing.InOutQuad }
        NumberAnimation { target: root; property: "shakeX"; to: -6 * root.u; duration: 70; easing.type: Easing.InOutQuad }
        NumberAnimation { target: root; property: "shakeX"; to: 3 * root.u; duration: 65; easing.type: Easing.InOutQuad }
        NumberAnimation { target: root; property: "shakeX"; to: 0; duration: 70; easing.type: Easing.OutQuad }
    }

    // ---- the hidden real input ---------------------------------------------------
    TextInput {
        id: input
        width: 1
        height: 1
        focus: true
        // Invisible by colour, not by opacity: an item at opacity 0 is not guaranteed to keep
        // keyboard focus. The text is masked (Password echo mode) AND transparent.
        color: "transparent"
        selectionColor: "transparent"
        selectedTextColor: "transparent"
        echoMode: TextInput.Password
        passwordCharacter: "\u2022"
        cursorVisible: false
        cursorDelegate: Item { width: 0; height: 0 }
        selectByMouse: false
        readOnly: root.busy
        maximumLength: 1024
        inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase

        Keys.onReturnPressed: root.submitted()
        Keys.onEnterPressed: root.submitted()
        onTextEdited: {
            root.generation += 1;
            root.edited();
            bump.restart();
            blink.restart();
        }
    }

    // ---- the box ---------------------------------------------------------------------
    Rectangle {
        id: box
        anchors.fill: parent
        radius: root.activeFocus ? 24 * root.u : height / 2
        color: root.error ? root.theme.errorContainer : root.theme.surfaceContainerHighest
        transformOrigin: Item.Center
        // applied to the box (not the root) so a parent can still transform the whole field
        transform: Translate { x: root.shakeX }

        Behavior on radius { SpringAnimation { spring: root.theme.spring; damping: root.theme.springDamping; epsilon: 0.25 } }
        Behavior on color { ColorAnimation { duration: root.theme.durMedium } }

        // tiny "key press" pulse
        property real pulse: 1
        scale: pulse
        SequentialAnimation {
            id: bump
            NumberAnimation { target: box; property: "pulse"; to: 1.014; duration: 50; easing.type: Easing.OutQuad }
            NumberAnimation { target: box; property: "pulse"; to: 1; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 3 }
        }

        // active indicator (Material filled text field): grows out from the middle when focused
        // It lives in the same strip as the dots and the label (dotsClip), so it can never run under
        // the unlock button on the right.
        Rectangle {
            id: indicator
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 7 * root.u
            height: 3 * root.u
            radius: height / 2
            x: dotsClip.x + (dotsClip.width - width) / 2
            width: (root.activeFocus || root.error) ? dotsClip.width : 0
            color: root.error ? root.theme.error : root.theme.primary
            Behavior on width { SpringAnimation { spring: 3.4; damping: 0.4; epsilon: 0.5 } }
            Behavior on color { ColorAnimation { duration: root.theme.durMedium } }
        }

        // hover state layer
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: root.theme.fgSurface
            opacity: hover.hovered && !root.activeFocus ? 0.06 : 0
            Behavior on opacity { NumberAnimation { duration: root.theme.durShort } }
        }

        HoverHandler { id: hover }
        TapHandler { onTapped: root.focusInput() }
        // cursor shape only; takes no mouse buttons
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.NoButton; cursorShape: Qt.IBeamCursor }

        // floating label
        Text {
            id: floatingLabel
            x: 22 * root.u
            y: root.floated ? 9 * root.u : (box.height - height) / 2
            text: root.busy ? root.busyLabel
                            : (root.error && root.errorText !== "" ? root.errorText : root.label)
            color: root.error ? root.theme.fgErrorContainer
                              : (root.activeFocus ? root.theme.primary : root.theme.fgSurfaceVariant)
            font.family: root.theme.fontFamily
            font.pixelSize: root.floated ? 12 * root.u : 16 * root.u
            elide: Text.ElideRight
            width: dotsClip.width

            Behavior on y { SpringAnimation { spring: root.theme.spring; damping: 0.4; epsilon: 0.25 } }
            Behavior on font.pixelSize { NumberAnimation { duration: root.theme.durMedium; easing.type: Easing.BezierSpline; easing.bezierCurve: root.theme.easeEmphasized } }
            Behavior on color { ColorAnimation { duration: root.theme.durMedium } }
        }

        // bubble dots + caret
        Item {
            id: dotsClip
            readonly property real step: 22 * root.u
            readonly property real dot: 17 * root.u
            readonly property real padLeft: 6 * root.u
            readonly property int shownDots: Math.min(input.length, root.maxDots)
            readonly property real contentWidth: padLeft + shownDots * step + 8 * root.u

            anchors.left: parent.left
            anchors.leftMargin: 22 * root.u
            anchors.right: goButton.left
            anchors.rightMargin: 10 * root.u
            height: 26 * root.u
            y: box.height / 2 - height / 2 + (root.floated ? 9 * root.u : 0)
            clip: true

            Behavior on y { SpringAnimation { spring: root.theme.spring; damping: 0.4; epsilon: 0.25 } }

            Item {
                id: dotsRow
                height: parent.height
                x: Math.min(0, dotsClip.width - dotsClip.contentWidth)

                Behavior on x { SpringAnimation { spring: 5; damping: 0.4; epsilon: 0.3 } }

                Repeater {
                    model: dotsClip.shownDots

                    delegate: BubbleDot {
                        x: dotsClip.padLeft + index * dotsClip.step
                        y: (dotsClip.height - height) / 2
                        size: dotsClip.dot
                        // Long passwords scroll the oldest dots out of the field. Those are not drawn
                        // and not animated (every key press reshuffles all of them).
                        readonly property real seenAt: x + dotsRow.x
                        live: seenAt > -dotsClip.step && seenAt < dotsClip.width + dotsClip.step
                        visible: live
                        shapeIndex: (index * 3 + root.generation) % MS.count()
                        color: index % 3 === 0 ? root.theme.primary
                                               : (index % 3 === 1 ? root.theme.tertiary : root.theme.secondary)
                    }
                }

                Rectangle {
                    id: caret
                    width: 2.5 * root.u
                    height: 22 * root.u
                    radius: width / 2
                    color: root.theme.primary
                    visible: root.activeFocus && !root.busy
                    x: dotsClip.padLeft + Math.min(input.cursorPosition, root.maxDots) * dotsClip.step
                       - (dotsClip.step - dotsClip.dot) / 2 - width / 2
                    y: (dotsClip.height - height) / 2

                    Behavior on x { SpringAnimation { spring: 7; damping: 0.45; epsilon: 0.3 } }

                    SequentialAnimation on opacity {
                        id: blink
                        running: caret.visible
                        loops: Animation.Infinite
                        NumberAnimation { to: 1; duration: 0 }
                        PauseAnimation { duration: 520 }
                        NumberAnimation { to: 0; duration: 110 }
                        PauseAnimation { duration: 420 }
                        NumberAnimation { to: 1; duration: 110 }
                    }
                }
            }
        }

        // unlock button
        Rectangle {
            id: goButton
            anchors.right: parent.right
            anchors.rightMargin: 8 * root.u
            anchors.verticalCenter: parent.verticalCenter
            width: box.height - 16 * root.u
            height: width
            color: root.theme.primary
            radius: btn.pressed ? width * 0.28 : ((btn.containsMouse || root.busy) ? width * 0.38 : width * 0.5)
            scale: btn.pressed ? 0.93 : 1

            Behavior on radius { SpringAnimation { spring: 5; damping: 0.3; epsilon: 0.2 } }
            Behavior on scale { SpringAnimation { spring: 6; damping: 0.35; epsilon: 0.002 } }

            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                color: root.theme.fgPrimary
                opacity: btn.pressed ? 0.16 : (btn.containsMouse ? 0.08 : 0)
                Behavior on opacity { NumberAnimation { duration: 100 } }
            }

            Icon {
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: btn.containsMouse ? 2 * root.u : 0
                name: "arrow"
                size: 24 * root.u
                color: root.theme.fgPrimary
                opacity: root.busy ? 0 : 1
                Behavior on opacity { NumberAnimation { duration: 120 } }
                Behavior on anchors.horizontalCenterOffset { SpringAnimation { spring: 6; damping: 0.4; epsilon: 0.1 } }
            }

            // busy indicator: Material 3 Expressive "loading indicator", a shape that keeps morphing
            MorphShape {
                id: spinner
                anchors.centerIn: parent
                width: 26 * root.u
                height: width
                color: root.theme.fgPrimary
                running: root.busy
                opacity: root.busy ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: 140 } }
            }

            MouseArea {
                id: btn
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    root.focusInput();
                    root.submitted();
                }
            }
        }
    }
}

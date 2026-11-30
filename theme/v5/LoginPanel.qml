// GENERATED from ../v6 by tools/make_v5.py - edit the v6 file and regenerate, do not edit this one.
import QtQuick 2.15

// The left login panel, top to bottom:
//   toolbar (day/night, power)   A. animated profile   B. password   C. account   D. session
// Sizes are expressed in units of `u`, so one number scales the whole panel. The card is an opaque
// tonal surface with very large corners: Material 3 Expressive uses colour and shape, not outlines
// and glass, to separate things.
Item {
    id: root

    property var theme
    property real u: 1

    // selected account
    property string userId: ""
    property string userName: ""
    property url userIcon: ""
    property int userIndex: 0
    property int userCount: 0
    // selected session
    property string sessionName: ""
    property int sessionIndex: 0
    property int sessionCount: 0

    property bool busy: false
    property int maxRows: 4

    signal loginRequested()
    signal userPicked(int index)
    signal sessionPicked(int index)
    signal schemeToggleRequested()

    readonly property real pad: 22 * u
    readonly property real spacing: 14 * u
    readonly property real innerWidth: width - 2 * pad
    readonly property real toolbarHeight: 52 * u
    readonly property real avatarSize: 128 * u
    readonly property real profileHeight: avatarSize + 10 * u + 34 * u
    // Height with both selectors closed. The card grows downward from here when one opens, so the
    // toolbar, avatar and password field never move.
    readonly property real collapsedHeight: 2 * pad + toolbarHeight + profileHeight + password.height + 58 * u + 58 * u + 4 * spacing

    height: collapsedHeight

    // ---- API ------------------------------------------------------------------------------
    function takePassword() { return password.takePassword(); }
    function clearPassword() { password.clearField(); }
    function focusPassword() { password.focusInput(); }
    function clearError() { password.error = false; }
    function collapseSelectors() { account.close(); session.close(); powerMenu.close(); }
    function flagError(text) {
        password.errorText = text;
        password.error = true;
        password.shake();
    }
    function playSuccess() { leaveAnim.start(); }
    // centre of the day/night button in the coordinate system of `target` (the origin of the reveal)
    function schemeButtonCenter(target) {
        return schemeButton.mapToItem(target, schemeButton.width / 2, schemeButton.height / 2);
    }

    // ---- entrance ---------------------------------------------------------------------------
    property real enter: 0
    property real leaving: 0

    function stage(i) {
        return Math.max(0, Math.min(1, (enter - i * 0.09) / 0.55));
    }

    SequentialAnimation {
        running: true
        PauseAnimation { duration: 180 }
        NumberAnimation {
            target: root
            property: "enter"
            from: 0
            to: 1.7
            duration: 1150
            easing.type: Easing.OutCubic
        }
    }

    NumberAnimation {
        id: leaveAnim
        target: root
        property: "leaving"
        from: 0
        to: 1
        duration: 260
        easing.type: Easing.InCubic
    }

    // ---- card -------------------------------------------------------------------------------
    Rectangle {
        id: card
        width: root.width
        height: column.height + 2 * root.pad
        radius: 44 * root.u
        color: root.theme.surfaceContainer
        opacity: Math.min(1, root.enter * 2) * (1 - root.leaving)
        scale: (0.95 + 0.05 * Math.min(1, root.enter)) * (1 - 0.04 * root.leaving)
        transformOrigin: Item.Center
        transform: Translate { y: (1 - Math.min(1, root.enter)) * 30 * root.u }

        Behavior on color { ColorAnimation { duration: 300 } }

        Column {
            id: column
            x: root.pad
            y: root.pad
            width: root.innerWidth
            spacing: root.spacing

            // toolbar: a button group (day/night | power) --------------------------------------
            Item {
                width: parent.width
                height: root.toolbarHeight
                opacity: root.stage(0)
                transform: Translate { y: (1 - root.stage(0)) * 18 * root.u }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 4 * root.u

                    ToolbarButton {
                        id: schemeButton
                        theme: root.theme
                        u: root.u
                        iconName: root.theme.dark ? "sun" : "moon"
                        visible: root.theme.hasAlt
                        pressedNeighbour: powerButton.pressed
                        onActivated: {
                            powerMenu.close();
                            root.schemeToggleRequested();
                        }
                    }
                    ToolbarButton {
                        id: powerButton
                        theme: root.theme
                        u: root.u
                        iconName: "power"
                        selected: powerMenu.open
                        pressedNeighbour: schemeButton.pressed
                        onActivated: {
                            account.close();
                            session.close();
                            powerMenu.open = !powerMenu.open;
                            powerMenu.armed = "";
                        }
                    }
                }
            }

            // A. profile -----------------------------------------------------------------------
            Item {
                width: parent.width
                height: root.profileHeight
                opacity: root.stage(1)
                transform: Translate { y: (1 - root.stage(1)) * 18 * root.u }

                ProfileAvatar {
                    id: avatar
                    anchors.horizontalCenter: parent.horizontalCenter
                    theme: root.theme
                    size: root.avatarSize
                    userId: root.userId
                    displayName: root.userName
                    iconSource: root.userIcon
                }

                SwapText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    width: parent.width
                    value: root.userName
                    color: root.theme.fgSurface
                    family: root.theme.fontFamily
                    pixelSize: 26 * root.u
                    weight: Font.Bold
                    letterSpacing: -0.2 * root.u
                    horizontalAlignment: Text.AlignHCenter
                }
            }

            // B. password ----------------------------------------------------------------------
            PasswordField {
                id: password
                width: parent.width
                height: 62 * root.u
                theme: root.theme
                u: root.u
                busy: root.busy
                opacity: root.stage(2)
                transform: Translate { y: (1 - root.stage(2)) * 18 * root.u }
                KeyNavigation.tab: account
                KeyNavigation.backtab: session

                onSubmitted: root.loginRequested()
                onEdited: root.clearError()
            }

            // C. account selector --------------------------------------------------------------
            Selector {
                id: account
                width: parent.width
                theme: root.theme
                u: root.u
                tone: "secondary"
                showAvatars: true
                avatarRole: "icon"
                currentAvatar: root.userIcon
                currentLabel: root.userName
                iconName: "person"
                title: "Account"
                valueText: root.userId
                listModel: userModel
                textRole: "realName"
                altRole: "name"
                currentIndex: root.userIndex
                itemCount: root.userCount
                maxRows: root.maxRows
                opacity: root.stage(3)
                transform: Translate { y: (1 - root.stage(3)) * 18 * root.u }
                KeyNavigation.tab: session
                KeyNavigation.backtab: password

                onPicked: function (index) { root.userPicked(index); }
                onOpenChanged: {
                    if (open) {
                        session.close();
                        powerMenu.close();
                    }
                }
            }

            // D. session selector --------------------------------------------------------------
            Selector {
                id: session
                width: parent.width
                theme: root.theme
                u: root.u
                tone: "tertiary"
                iconName: "monitor"
                title: "Session"
                valueText: root.sessionName
                listModel: sessionModel
                textRole: "name"
                currentIndex: root.sessionIndex
                itemCount: root.sessionCount
                maxRows: root.maxRows
                opacity: root.stage(4)
                transform: Translate { y: (1 - root.stage(4)) * 18 * root.u }
                KeyNavigation.tab: password
                KeyNavigation.backtab: account

                onPicked: function (index) { root.sessionPicked(index); }
                onOpenChanged: {
                    if (open) {
                        account.close();
                        powerMenu.close();
                    }
                }
            }
        }

        // power menu: floats over the avatar, below the toolbar
        PowerMenu {
            id: powerMenu
            z: 10
            theme: root.theme
            u: root.u
            x: root.pad + (root.innerWidth - width) / 2
            y: root.pad + root.toolbarHeight + 8 * root.u
        }
    }
}

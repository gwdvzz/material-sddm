// GENERATED from ../v6 by tools/make_v5.py - edit the v6 file and regenerate, do not edit this one.
import QtQuick 2.15

// Pixel Bubble - Material 3 Expressive SDDM theme.
//
// Everything that matters at login time goes through SDDM's own objects:
//   userModel / sessionModel   the real account and session lists
//   sddm.login(user, pw, idx)  the real authentication call; idx is a sessionModel index,
//                              so the session picked in the selector is the one SDDM launches
//   sddm.onLoginFailed/Succeeded
// The theme never authenticates anything itself and never stores or logs the password.
Item {
    id: root

    focus: true

    Theme { id: appTheme }

    // ------------------------------------------------------------------ layout
    // One scale factor drives the whole panel; everything is derived from the actual window size.
    readonly property real u: Math.max(0.68, Math.min(1.45, Math.min(width / 1500, height / 880)))
    readonly property bool stacked: width < 780 || width / Math.max(1, height) < 1.15
    readonly property real margin: Math.max(20, 48 * u)
    readonly property real panelW: Math.min(340 * u, Math.max(220, width - 2 * margin))
    // In landscape the panel sits in the top-left corner (not vertically centred), so the account and
    // session lists have the whole lower part of the screen to open into. How many rows fit there
    // decides maxRows; in portrait the panel sits at the bottom and keeps a fixed reserve instead.
    readonly property real landscapeY: margin * 1.15
    readonly property int maxRows: stacked ? (height >= 760 ? 4 : 3)
                                           : Math.max(2, Math.min(7, Math.floor((height - landscapeY - panel.collapsedHeight - margin - 3 * u) / (53 * u))))
    // room an opened selector may need below the collapsed panel (portrait layout)
    readonly property real expandReserve: maxRows * 53 * u + 6 * u
    readonly property real dateBlockH: (26 + 44) * u

    readonly property real panelX: stacked ? (width - panelW) / 2 : margin
    readonly property real panelY: stacked ? height - margin - panel.collapsedHeight - expandReserve : landscapeY

    // Region the clock may use.
    readonly property real regionTop: margin
    readonly property real regionBottom: stacked ? panelY - margin : height - margin
    readonly property real budgetH: Math.max(60, regionBottom - regionTop - dateBlockH)
    readonly property real ghByHeight: Math.min(budgetH / 1.98 * 0.94, height * 0.44)
    readonly property real freeLeft: stacked ? margin : panelX + panelW + margin
    readonly property real freeRight: width - margin
    readonly property real halfAvail: Math.min(width / 2 - freeLeft, freeRight - width / 2)
    readonly property real ghCentered: Math.min(ghByHeight, Math.max(0, halfAvail * 2) * 0.92 / 1.28)
    readonly property real ghShifted: Math.min(ghByHeight, Math.max(0, freeRight - freeLeft) * 0.92 / 1.28)
    // Keep the clock on the true screen centre when it fits there; otherwise centre it in the free area.
    readonly property bool clockCentered: stacked || ghCentered >= ghShifted * 0.8
    readonly property real glyphH: Math.max(48, clockCentered ? ghCentered : ghShifted)
    readonly property real clockCX: clockCentered ? width / 2 : (freeLeft + freeRight) / 2
    readonly property real clockCY: stacked ? (regionTop + regionBottom) / 2 : height / 2

    // -------------------------------------------------------------------- time
    property date now: new Date()
    readonly property bool use24h: {
        var f = appTheme.cfg("clock_format");
        if (f === "12") return false;
        if (f === "24") return true;
        return !/a/i.test(Qt.locale().timeFormat(Locale.ShortFormat));
    }

    // Wakes once per minute (aligned to the minute boundary), not every second.
    Timer {
        id: tick
        interval: 1000
        repeat: false
        running: true
        onTriggered: {
            root.now = new Date();
            interval = 60000 - (root.now.getSeconds() * 1000 + root.now.getMilliseconds()) + 30;
            restart();
        }
    }

    // ------------------------------------------------------------------- state
    property int userIndex: Math.max(0, userModel.lastIndex)
    property int sessionIndex: Math.max(0, sessionModel.lastIndex)
    property string userLogin: ""
    property string userDisplay: ""
    property url userIcon: ""
    property bool userNeedsPassword: true
    property string sessionName: ""
    property string sessionFile: ""
    property bool busy: false

    // Which compositor's wallpaper belongs to the selected session? Matched against the session's
    // .desktop file name and display name, using whatever wallpaper keys were published.
    function keyForSession(file, name) {
        var f = String(file || "").toLowerCase();
        f = f.substring(f.lastIndexOf("/") + 1).replace(/\.desktop$/, "");
        var n = String(name || "").toLowerCase();
        var keys = appTheme.wallpaperKeys;
        for (var i = 0; i < keys.length; i++) {
            if (keys[i] === "default")
                continue;
            if (f.indexOf(keys[i]) >= 0 || n.indexOf(keys[i]) >= 0)
                return keys[i];
        }
        return "";
    }

    readonly property string compositorKey: keyForSession(sessionFile, sessionName)
    readonly property string wallpaperKey: compositorKey !== "" ? compositorKey
                                          : (appTheme.wallpaperPath("default") !== "" ? "default" : "")

    // SDDM's models can only be read per row from inside a delegate, so these invisible
    // mirrors publish the selected row's values. They are driven by the real models.
    Repeater {
        id: userMirror
        model: userModel

        delegate: Item {
            visible: false
            width: 0
            height: 0

            readonly property bool current: index === root.userIndex

            function publish() {
                var login = model.name !== undefined ? String(model.name) : "";
                var real = model.realName !== undefined ? String(model.realName) : "";
                var icon = model.icon !== undefined ? String(model.icon) : "";
                if (icon !== "" && icon.indexOf("/") === 0)
                    icon = "file://" + icon;
                // login name first: the avatar starts its swap animation on that change
                root.userLogin = login;
                root.userDisplay = real !== "" ? real : login;
                root.userIcon = icon;
                root.userNeedsPassword = model.needsPassword === undefined ? true : !!model.needsPassword;
            }

            onCurrentChanged: {
                if (current)
                    publish();
            }
            Component.onCompleted: {
                if (current)
                    publish();
            }
        }
    }

    Repeater {
        id: sessionMirror
        model: sessionModel

        delegate: Item {
            visible: false
            width: 0
            height: 0

            readonly property bool current: index === root.sessionIndex

            function publish() {
                root.sessionFile = model.file !== undefined ? String(model.file) : "";
                root.sessionName = model.name !== undefined ? String(model.name) : "";
            }

            onCurrentChanged: {
                if (current)
                    publish();
            }
            Component.onCompleted: {
                if (current)
                    publish();
            }
        }
    }

    // ------------------------------------------------------------------- login
    function submit() {
        if (busy)
            return;
        if (userLogin === "") {
            panel.flagError("No account selected");
            return;
        }
        var pw = panel.takePassword();
        if (pw.length === 0 && userNeedsPassword) {
            panel.flagError("Enter your password");
            Qt.callLater(panel.focusPassword);
            return;
        }
        panel.clearError();
        busy = true;
        watchdog.restart();
        // Real authentication: SDDM talks to PAM and starts the session at sessionIndex.
        sddm.login(userLogin, pw, sessionIndex);
    }

    Connections {
        target: sddm

        function onLoginFailed() {
            watchdog.stop();
            root.busy = false;
            panel.flagError(root.userNeedsPassword ? "Incorrect password" : "Login failed");
            Qt.callLater(panel.focusPassword);
        }

        function onLoginSucceeded() {
            watchdog.stop();
            panel.playSuccess();
        }
    }

    // In SDDM's test mode nothing answers a login attempt. Do not hang in the busy state forever.
    Timer {
        id: watchdog
        interval: 20000
        repeat: false
        onTriggered: {
            root.busy = false;
            panel.flagError("No answer from SDDM (login does not work in preview mode)");
            panel.focusPassword();
        }
    }

    // ------------------------------------------------------------------- start-up
    // The panel appears in the middle of the screen, then glides to the left; as it leaves, the clock
    // starts its own entrance. `intro` runs 0 (panel centred) to 1 (panel in its place).
    property real intro: 0
    property bool clockStarted: false
    readonly property real panelCenterX: (width - panelW) / 2
    readonly property real panelCenterY: Math.max(margin, (height - panel.collapsedHeight) / 2)

    SequentialAnimation {
        running: true

        // wallpaper fades in; the panel's own entrance (rise, fade, staggered rows) plays in the centre
        PauseAnimation { duration: 1500 }
        ScriptAction { script: clockStartTimer.start() }
        NumberAnimation {
            target: root
            property: "intro"
            from: 0
            to: 1
            duration: 950
            easing.type: Easing.BezierSpline
            easing.bezierCurve: appTheme.easeEmphasized
        }
    }

    Timer {
        id: clockStartTimer
        interval: 260
        onTriggered: root.clockStarted = true
    }

    // ------------------------------------------------------------------ visuals
    // Everything the day/night reveal has to capture lives in `stage`; the reveal overlay and the
    // button itself sit above it.
    Item {
        id: stage
        anchors.fill: parent

        Background {
            id: background
            anchors.fill: parent
            theme: appTheme
            activeKey: root.wallpaperKey
            stacked: root.stacked
        }

        // click outside the panel: close any open selector and return to the password field
        MouseArea {
            anchors.fill: parent
            onPressed: function (mouse) {
                panel.collapseSelectors();
                panel.focusPassword();
                mouse.accepted = false;
            }
        }

        PixelClock {
            id: clock
            theme: appTheme
            u: root.u
            now: root.now
            use24h: root.use24h
            active: root.clockStarted
            glyphHeight: root.glyphH
            x: root.clockCX - width / 2
            y: root.clockCY - height / 2
        }

        LoginPanel {
            id: panel
            theme: appTheme
            u: root.u
            x: root.panelCenterX + (root.panelX - root.panelCenterX) * root.intro
            y: root.panelCenterY + (root.panelY - root.panelCenterY) * root.intro
            width: root.panelW
            maxRows: root.maxRows

            userId: root.userLogin
            userName: root.userDisplay
            userIcon: root.userIcon
            userIndex: root.userIndex
            userCount: userMirror.count
            sessionName: root.sessionName
            sessionIndex: root.sessionIndex
            sessionCount: sessionMirror.count
            busy: root.busy

            onLoginRequested: root.submit()
            onSchemeToggleRequested: root.toggleScheme()
            onUserPicked: function (index) {
                if (index !== root.userIndex) {
                    panel.clearPassword();
                    panel.clearError();
                    root.userIndex = index;
                }
                Qt.callLater(panel.focusPassword);
            }
            onSessionPicked: function (index) {
                root.sessionIndex = index;
                Qt.callLater(panel.focusPassword);
            }
        }
    }

    // ---------------------------------------------------------------- day / night
    property bool revealing: false

    function toggleScheme() {
        if (revealing || !appTheme.hasAlt)
            return;
        var c = panel.schemeButtonCenter(root);
        var cx = c.x, cy = c.y;
        if (revealLoader.status === Loader.Ready && revealLoader.item) {
            var far = Math.max(Math.sqrt(cx * cx + cy * cy), Math.sqrt((width - cx) * (width - cx) + cy * cy),
                               Math.sqrt(cx * cx + (height - cy) * (height - cy)),
                               Math.sqrt((width - cx) * (width - cx) + (height - cy) * (height - cy)));
            revealing = true;
            revealLoader.item.start(cx, cy, far);
        } else {
            appTheme.alt = !appTheme.alt;           // no reveal available: switch at once
        }
        Qt.callLater(panel.focusPassword);
    }

    // The reveal needs QtQuick.Effects (Qt 6) / a working ShaderEffect (Qt 5); if that is unavailable
    // the scheme still switches, just without the animation. It sits above everything, including the
    // panel, so the circle can grow out of the panel's day/night button and cover the whole screen.
    Loader {
        id: revealLoader
        anchors.fill: parent
        z: 50
        source: "ThemeReveal.qml"

        onLoaded: item.target = stage
        onStatusChanged: {
            if (status === Loader.Error)
                console.warn("pixel-bubble: circular reveal unavailable, the day/night button will switch without animation");
        }
    }

    Connections {
        target: revealLoader.item

        function onSwitchNow() { appTheme.alt = !appTheme.alt; }
        function onFinished() { root.revealing = false; }
    }

    Component.onCompleted: Qt.callLater(panel.focusPassword)
}

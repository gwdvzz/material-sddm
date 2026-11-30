import QtQuick 2.15

// Entry point. It contains no Qt Quick module imports other than QtQuick itself, so it loads
// on both the Qt 5 and the Qt 6 SDDM greeter. The real theme exists twice:
//
//   v6/   written for the Qt 6 greeter (unversioned QtQuick.Shapes / QtQuick.Effects imports)
//   v5/   the same files for the Qt 5 greeter (QtQuick.Shapes 1.15, QtGraphicalEffects);
//         generated from v6/ by tools/make_v5.py
//
// The variant that matches the running greeter loads; the other one fails its imports, which
// is harmless and logged. If neither can load, a plain emergency login is shown instead of
// a blank screen, so you can always sign in.
Item {
    id: root

    property int attempt: 0
    property bool failed: false
    readonly property var variants: ["v6/Main.qml", "v5/Main.qml"]

    Loader {
        id: loader
        anchors.fill: parent
        source: root.variants[root.attempt]

        onStatusChanged: {
            if (status === Loader.Ready) {
                console.log("pixel-bubble: loaded variant " + root.variants[root.attempt]);
            } else if (status === Loader.Error) {
                console.warn("pixel-bubble: variant " + root.variants[root.attempt] + " could not be loaded");
                if (root.attempt < root.variants.length - 1) {
                    root.attempt += 1;
                } else {
                    console.warn("pixel-bubble: NO VARIANT COULD BE LOADED");
                    root.failed = true;
                    Qt.callLater(function () { emergencyPassword.forceActiveFocus(); });
                }
            }
        }
    }

    // ---- emergency login: deliberately plain, no theme dependencies ------------------------
    Rectangle {
        anchors.fill: parent
        visible: root.failed
        color: "#1b1b1b"

        Column {
            anchors.centerIn: parent
            width: Math.min(parent.width - 48, 440)
            spacing: 14

            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                color: "#e8e8e8"
                font.pixelSize: 20
                text: "The Pixel Bubble theme could not be loaded."
            }
            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                color: "#b8b8b8"
                font.pixelSize: 14
                text: "This is a plain emergency login so you are not locked out. To see why, run: journalctl -b -u sddm | grep pixel-bubble. To go back to your old theme: sudo rm /etc/sddm.conf.d/zz-pixel-bubble.conf"
            }
            Text {
                width: parent.width
                color: "#e8e8e8"
                font.pixelSize: 16
                text: "User: " + userModel.lastUser
            }
            Rectangle {
                width: parent.width
                height: 44
                color: "#2a2a2a"
                border.color: emergencyPassword.activeFocus ? "#d4d4d4" : "#777777"
                border.width: 2

                TextInput {
                    id: emergencyPassword
                    anchors.fill: parent
                    anchors.margins: 10
                    verticalAlignment: TextInput.AlignVCenter
                    echoMode: TextInput.Password
                    color: "#ffffff"
                    font.pixelSize: 18
                    focus: true

                    Keys.onReturnPressed: root.emergencyLogin()
                    Keys.onEnterPressed: root.emergencyLogin()
                }
            }
            Text {
                id: emergencyMessage
                width: parent.width
                color: "#f2b8b5"
                font.pixelSize: 14
                text: ""
            }
        }
    }

    function emergencyLogin() {
        var pw = emergencyPassword.text;
        emergencyPassword.text = "";
        emergencyMessage.text = "";
        sddm.login(userModel.lastUser, pw, Math.max(0, sessionModel.lastIndex));
    }

    Connections {
        target: sddm

        function onLoginFailed() {
            if (root.failed)
                emergencyMessage.text = "Incorrect password";
        }
    }
}

// GENERATED from ../v6 by tools/make_v5.py - edit the v6 file and regenerate, do not edit this one.
import QtQuick 2.15

// Wallpaper layer.
//
// Every published wallpaper gets one persistent Image. They are decoded once and
// then only faded in and out, so switching session never reloads a file. The
// image that becomes active is faded in ON TOP of the one that is currently
// shown (which stays fully opaque until the fade has finished), so the
// crossfade never dips through the backdrop.
Item {
    id: root

    property var theme
    property string activeKey: ""      // wallpaper key to show; "" shows only the palette backdrop
    property bool stacked: false       // portrait layouts put the panel at the bottom
    property int stackCounter: 0

    // Decode no more than this many pixels on the long edge. Cover-fitting needs one
    // dimension of the image to reach the screen size, so allow some headroom for
    // wallpapers whose aspect ratio differs from the screen's.
    readonly property int bound: Math.ceil(Math.max(width, height) * 1.35)

    // Palette backdrop: what you see while an image loads, and for sessions without a wallpaper.
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: root.theme.surfaceContainerLow }
            GradientStop { position: 1.0; color: root.theme.surface }
        }
    }

    Repeater {
        id: images
        model: root.theme.wallpaperKeys

        delegate: Image {
            id: img

            property string wpKey: modelData
            readonly property bool wanted: root.activeKey === wpKey
            readonly property bool shown: wanted && status === Image.Ready

            function fadeTo(target) {
                fader.stop();
                fader.from = opacity;
                fader.to = target;
                fader.restart();
            }

            anchors.fill: parent
            source: root.bound > 0 ? root.theme.wallpaperUrl(wpKey) : ""
            asynchronous: true
            cache: true
            smooth: true
            mipmap: false
            fillMode: Image.PreserveAspectCrop      // cover, never stretch
            horizontalAlignment: Image.AlignHCenter
            verticalAlignment: Image.AlignVCenter
            sourceSize: Qt.size(root.bound, root.bound)
            opacity: 0
            visible: opacity > 0

            onShownChanged: {
                if (shown)
                    root.reveal(img);
            }

            // visible in the terminal of preview.sh and in: journalctl -b -u sddm | grep pixel-bubble
            onStatusChanged: {
                if (status === Image.Ready)
                    console.log("pixel-bubble: wallpaper " + wpKey + " loaded");
                else if (status === Image.Error)
                    console.warn("pixel-bubble: wallpaper " + wpKey + " could not be loaded from " + source
                                 + " (missing file, unreadable, or a format Qt has no decoder for, e.g. WebP needs qt5/qt6-imageformats)");
            }

            NumberAnimation {
                id: fader
                target: img
                property: "opacity"
                duration: 700
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root.theme.easeEmphasized
                onFinished: {
                    if (img.opacity >= 0.999)
                        root.settle(img);
                }
            }
        }
    }

    function reveal(img) {
        if (img.opacity >= 0.999) {
            // Already fully visible underneath: just fade away whatever is covering it.
            for (var i = 0; i < images.count; i++) {
                var other = images.itemAt(i);
                if (other !== img && other.opacity > 0)
                    other.fadeTo(0);
            }
            return;
        }
        img.z = ++stackCounter;
        img.fadeTo(1);
    }

    // The newly shown image is opaque now, so everything below it can be hidden for free.
    function settle(img) {
        for (var i = 0; i < images.count; i++) {
            var other = images.itemAt(i);
            if (other !== img && other.z < img.z)
                other.opacity = 0;
        }
    }

    onActiveKeyChanged: {
        if (activeKey === "") {
            for (var i = 0; i < images.count; i++)
                images.itemAt(i).fadeTo(0);
        }
    }

    // Readability layer, derived from the palette (black scrim in dark schemes, surface wash in light
    // ones) plus extra weight behind the panel: left edge in landscape, bottom edge in portrait.
    // Both are one gradient, so every frame blends the full screen once instead of twice. The alpha at
    // each stop is the result of laying the extra weight over the flat scrim.
    Rectangle {
        id: scrim
        anchors.fill: parent

        readonly property real flat: root.theme.scrimAlpha
        readonly property color tint: root.theme.scrimColor
        function over(extra) { return flat + extra * (1 - flat); }

        gradient: Gradient {
            orientation: root.stacked ? Gradient.Vertical : Gradient.Horizontal
            GradientStop {
                position: 0.0
                color: Qt.rgba(scrim.tint.r, scrim.tint.g, scrim.tint.b, scrim.over(root.stacked ? 0.0 : 0.34))
            }
            GradientStop {
                position: 0.5
                color: Qt.rgba(scrim.tint.r, scrim.tint.g, scrim.tint.b, scrim.over(0.0))
            }
            GradientStop {
                position: 1.0
                color: Qt.rgba(scrim.tint.r, scrim.tint.g, scrim.tint.b, scrim.over(root.stacked ? 0.34 : 0.0))
            }
        }
    }
}

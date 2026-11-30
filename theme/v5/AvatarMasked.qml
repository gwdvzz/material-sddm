// GENERATED from ../v6 by tools/make_v5.py - edit the v6 file and regenerate, do not edit this one.
import QtQuick 2.15

// Avatar photo clipped to a circle on a Qt 5 greeter. No extra package is needed: a ShaderEffect
// with an inline GLSL fragment shader does the masking (Qt 5 accepts shader source strings).
// If the shader cannot be used (software rendering, compile error), `ready` stays false and the
// user's initial is shown instead.
Item {
    id: root

    property url source
    readonly property bool ready: photo.status === Image.Ready && mask.status === ShaderEffect.Compiled

    // The photo, cropped to fill a square; rendered to a texture and never shown directly.
    Item {
        id: holder
        anchors.fill: parent
        visible: false
        layer.enabled: true

        Image {
            id: photo
            anchors.fill: parent
            source: root.source
            sourceSize: Qt.size(256, 256)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            smooth: true
            mipmap: true

            onStatusChanged: {
                if (status === Image.Error)
                    console.warn("pixel-bubble: avatar picture could not be loaded from " + source);
                else if (status === Image.Ready)
                    console.log("pixel-bubble: avatar picture loaded");
            }
        }
    }

    ShaderEffect {
        id: mask
        anchors.fill: parent
        // visible as soon as the photo is there; the shader is only compiled once the item is rendered,
        // so visibility must not depend on the compile status (that would never become true)
        visible: photo.status === Image.Ready
        property variant src: holder
        property real edge: 1.5 / Math.max(1, width)

        fragmentShader: "
            varying highp vec2 qt_TexCoord0;
            uniform sampler2D src;
            uniform lowp float qt_Opacity;
            uniform highp float edge;
            void main() {
                highp float d = distance(qt_TexCoord0, vec2(0.5));
                lowp float a = 1.0 - smoothstep(0.5 - edge, 0.5, d);
                gl_FragColor = texture2D(src, qt_TexCoord0) * a * qt_Opacity;
            }"

        onStatusChanged: {
            if (status === ShaderEffect.Error)
                console.warn("pixel-bubble: avatar mask shader failed: " + log);
        }
    }
}

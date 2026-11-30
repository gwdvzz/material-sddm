// GENERATED from ../v6 by tools/make_v5.py - edit the v6 file and regenerate, do not edit this one.
import QtQuick 2.15

// Single source of truth for colours, wallpapers and motion.
//
// Colours and wallpaper paths are NOT defined here. They come from the
// generated theme.conf.user (written by sddm-pixel-bubble-sync from the
// existing Matugen palette) via SDDM's `config` object. If no palette has been
// published yet, a neutral grey fallback is used on purpose, so the theme never
// invents an accent colour of its own.
QtObject {
    id: theme

    // ---------------------------------------------------------------- config

    function cfg(key) {
        try {
            var v = config[key];
            if (v === undefined || v === null)
                return "";
            return String(v).replace(/^"+|"+$/g, "");
        } catch (e) {
            return "";
        }
    }

    // ---------------------------------------------------------------- palette

    // false: the scheme that was published (the one your desktop uses); true: the opposite scheme,
    // used by the day/night button. The switch itself is done by Main, inside the circular reveal.
    property bool alt: false

    readonly property bool paletteLoaded: cfg("color_primary") !== ""
    // The opposite scheme exists if the helper published one (exact or derived); without any palette
    // the neutral fallback has both a dark and a light version.
    readonly property bool hasAlt: !paletteLoaded || cfg("alt_color_primary") !== ""

    readonly property bool publishedDark: {
        var m = cfg("scheme_mode");
        if (m === "light") return false;
        if (m === "dark") return true;
        return true;
    }
    readonly property bool dark: publishedDark !== alt

    // Naming note: the text-on-colour roles are called fgSurface, fgPrimary, ... and NOT onSurface, onPrimary.
    // A QML property named on<Name> is treated like a signal handler when <name> is also a property of
    // the same object (surface, primary, ...): it never receives its value and stays black. That was the
    // cause of the black text in every earlier version; do not rename them back.
    //
    // No colour maths happens here on purpose. The sync helper publishes COMPLETE schemes (every role
    // present, every text colour with real contrast on its surface); this file only reads them.
    // Neutral greys are used only for roles that were not published at all, and carry no accent hue.
    function neutral(role) {
        var d = {
            "surface": "#141414",
            "surface_container_low": "#1b1b1b",
            "surface_container": "#1f1f1f",
            "surface_container_high": "#292929",
            "surface_container_highest": "#343434",
            "on_surface": "#e6e6e6",
            "on_surface_variant": "#c4c4c4",
            "outline": "#8e8e8e",
            "outline_variant": "#444444",
            "primary": "#d4d4d4",
            "on_primary": "#1c1c1c",
            "primary_container": "#3d3d3d",
            "on_primary_container": "#ebebeb",
            "secondary": "#bdbdbd",
            "on_secondary": "#1c1c1c",
            "secondary_container": "#444444",
            "on_secondary_container": "#e0e0e0",
            "tertiary": "#a9a9a9",
            "on_tertiary": "#1c1c1c",
            "tertiary_container": "#4a4a4a",
            "on_tertiary_container": "#e0e0e0",
            "error": "#ffb4ab",
            "on_error": "#690005",
            "error_container": "#93000a",
            "on_error_container": "#ffdad6",
            "scrim": "#000000"
        };
        var l = {
            "surface": "#f6f6f6",
            "surface_container_low": "#f0f0f0",
            "surface_container": "#eaeaea",
            "surface_container_high": "#e4e4e4",
            "surface_container_highest": "#dedede",
            "on_surface": "#1b1b1b",
            "on_surface_variant": "#444444",
            "outline": "#747474",
            "outline_variant": "#c4c4c4",
            "primary": "#3f3f3f",
            "on_primary": "#ffffff",
            "primary_container": "#e0e0e0",
            "on_primary_container": "#1b1b1b",
            "secondary": "#5a5a5a",
            "on_secondary": "#ffffff",
            "secondary_container": "#e2e2e2",
            "on_secondary_container": "#1b1b1b",
            "tertiary": "#6a6a6a",
            "on_tertiary": "#ffffff",
            "tertiary_container": "#e6e6e6",
            "on_tertiary_container": "#1b1b1b",
            "error": "#ba1a1a",
            "on_error": "#ffffff",
            "error_container": "#ffdad6",
            "on_error_container": "#410002",
            "scrim": "#000000"
        };
        return dark ? d[role] : l[role];
    }

    // Colours are published as "x" + 6 hex digits (no '#', so the value can never be mistaken for
    // a comment or a number by the config parser). The opposite scheme is published as alt_color_*.
    function pick(role) {
        var v = cfg((alt ? "alt_color_" : "color_") + role);
        if (/^x[0-9a-fA-F]{6}$/.test(v))
            return "#" + v.substring(1);
        return neutral(role);
    }

    readonly property color surface: pick("surface")
    readonly property color fgSurface: pick("on_surface")
    readonly property color fgSurfaceVariant: pick("on_surface_variant")
    readonly property color surfaceContainerLow: pick("surface_container_low")
    readonly property color surfaceContainer: pick("surface_container")
    readonly property color surfaceContainerHigh: pick("surface_container_high")
    readonly property color surfaceContainerHighest: pick("surface_container_highest")
    readonly property color primary: pick("primary")
    readonly property color fgPrimary: pick("on_primary")
    readonly property color primaryContainer: pick("primary_container")
    readonly property color fgPrimaryContainer: pick("on_primary_container")
    readonly property color secondary: pick("secondary")
    readonly property color fgSecondary: pick("on_secondary")
    readonly property color secondaryContainer: pick("secondary_container")
    readonly property color fgSecondaryContainer: pick("on_secondary_container")
    readonly property color tertiary: pick("tertiary")
    readonly property color fgTertiary: pick("on_tertiary")
    readonly property color tertiaryContainer: pick("tertiary_container")
    readonly property color fgTertiaryContainer: pick("on_tertiary_container")
    readonly property color error: pick("error")
    readonly property color fgError: pick("on_error")
    readonly property color errorContainer: pick("error_container")
    readonly property color fgErrorContainer: pick("on_error_container")
    readonly property color outline: pick("outline")
    readonly property color outlineVariant: pick("outline_variant")
    readonly property color scrim: pick("scrim")

    // Readability layer over the wallpaper: black scrim in dark schemes, a surface wash in light ones.
    readonly property color scrimColor: dark ? scrim : surface
    readonly property real scrimAlpha: dark ? 0.42 : 0.40

    // ------------------------------------------------------------ typography

    readonly property string fontFamily: {
        var f = cfg("font_family");
        return f !== "" ? f : Qt.application.font.family;
    }

    // ------------------------------------------------------------ wallpapers

    function wallpaperPath(key) {
        return cfg("wallpaper_" + key);
    }

    function wallpaperUrl(key) {
        var p = wallpaperPath(key);
        if (p === "")
            return "";
        return p.indexOf("file://") === 0 ? p : "file://" + p;
    }

    // Keys that actually have a published wallpaper (e.g. "niri", "hyprland", "default").
    readonly property var wallpaperKeys: {
        var raw = cfg("wallpaper_keys");
        var out = [];
        if (raw !== "") {
            var parts = raw.split(/\s+/);
            for (var i = 0; i < parts.length; i++) {
                if (parts[i] !== "" && wallpaperPath(parts[i]) !== "" && out.indexOf(parts[i]) < 0)
                    out.push(parts[i]);
            }
        }
        if (wallpaperPath("default") !== "" && out.indexOf("default") < 0)
            out.push("default");
        return out;
    }

    // ---------------------------------------------------------------- motion

    // Material 3 emphasized easing curves (cubic-bezier control points).
    readonly property var easeEmphasized: [0.2, 0.0, 0.0, 1.0, 1.0, 1.0]
    readonly property var easeDecel: [0.05, 0.7, 0.1, 1.0, 1.0, 1.0]
    readonly property var easeAccel: [0.3, 0.0, 0.8, 0.15, 1.0, 1.0]

    readonly property int durShort: 150
    readonly property int durMedium: 300
    readonly property int durLong: 500

    // Spatial springs: slightly under-damped so shape and position changes settle with a small bounce.
    readonly property real spring: 3.6
    readonly property real springDamping: 0.32

    Component.onCompleted: {
        console.log("pixel-bubble: palette " + (paletteLoaded ? "loaded (source: " + cfg("palette_source") + ", mode " + (dark ? "dark" : "light")
                                                                  + ", opposite scheme " + (hasAlt ? "available" : "missing") + ")"
                                                              : "NOT published - using neutral fallback")
                    + "; text colours: on_surface " + fgSurface + " on surface " + surface
                    + " (published: color_on_surface=" + cfg("color_on_surface") + ")"
                    + "; wallpapers: " + (wallpaperKeys.length > 0 ? wallpaperKeys.join(", ") : "none published"));
    }
}

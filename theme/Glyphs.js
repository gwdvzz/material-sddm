.pragma library

// Bubble clock glyphs.
//
// Every digit is one continuous stroke described on a 100 x 160 box and
// resampled to exactly K points by arc length. Because all digits share the
// same point count, one digit can morph into another by interpolating the
// points pairwise. The stroke is drawn very thick with round caps and joins,
// which is what gives the numerals their bubbly Pixel look.

var K = 64;
var BOX_W = 100;
var BOX_H = 160;
// Pixel "Bubble" look: a very fat stroke, so the counters of 0, 6, 8, 9 shrink to a slit or a dot.
// The centreline of every glyph sits INSET units inside the box, so the stroke edge reaches the box edge.
var STROKE = 44;
var INSET = 22;
// Outline rings drawn around each digit (box units): a thin dark line, then a wide light ring.
var LINE = 2.4;
var RING = 8;

// The raw glyph shapes below were drawn for an inset of RAW_INSET; _fit() rescales them.
var RAW_INSET = 18;

var _cache = {};

function _line(a, b, n) {
    var out = [];
    for (var i = 0; i <= n; i++) {
        var t = i / n;
        out.push([a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t]);
    }
    return out;
}

// Elliptical arc. Angles are in degrees, screen coordinates (y points down),
// so increasing angles run clockwise on screen. 270 is the top of the ellipse.
function _arc(cx, cy, rx, ry, a0, a1, n) {
    var out = [];
    for (var i = 0; i <= n; i++) {
        var t = (a0 + (a1 - a0) * i / n) * Math.PI / 180;
        out.push([cx + rx * Math.cos(t), cy + ry * Math.sin(t)]);
    }
    return out;
}

function _cubic(p0, p1, p2, p3, n) {
    var out = [];
    for (var i = 0; i <= n; i++) {
        var t = i / n, u = 1 - t;
        out.push([
            u * u * u * p0[0] + 3 * u * u * t * p1[0] + 3 * u * t * t * p2[0] + t * t * t * p3[0],
            u * u * u * p0[1] + 3 * u * u * t * p1[1] + 3 * u * t * t * p2[1] + t * t * t * p3[1]
        ]);
    }
    return out;
}

function _join() {
    var out = [];
    for (var i = 0; i < arguments.length; i++) {
        var seg = arguments[i];
        // drop the first point of every following segment (it repeats the previous end)
        for (var j = (i === 0 ? 0 : 1); j < seg.length; j++)
            out.push(seg[j]);
    }
    return out;
}

function _superellipse(cx, cy, a, b, n, startDeg, steps) {
    var out = [];
    for (var i = 0; i <= steps; i++) {
        var t = (startDeg + 360 * i / steps) * Math.PI / 180;
        var c = Math.cos(t), s = Math.sin(t);
        var e = 2 / n;
        out.push([
            cx + a * (c < 0 ? -1 : 1) * Math.pow(Math.abs(c), e),
            cy + b * (s < 0 ? -1 : 1) * Math.pow(Math.abs(s), e)
        ]);
    }
    return out;
}

function _rot180(pts) {
    var out = [];
    for (var i = 0; i < pts.length; i++)
        out.push([BOX_W - pts[i][0], BOX_H - pts[i][1]]);
    return out;
}

function _six() {
    return _join(
        _cubic([76, 22], [28, 8], [18, 64], [18, 104], 40),
        _arc(50, 104, 32, 38, 180, 540, 80)
    );
}

// The 4: stem, diagonal and crossbar (raw glyph coordinates, see RAW_INSET). With the fat stroke the
// triangle between them is narrower than the stroke itself, so the fill would close it completely.
// fourHole() describes a small window that BubbleDigit draws on top to keep the 4 open.
var FOUR = {
    top: [66, 20],
    left: [18, 100],
    right: [84, 100],
    foot: [66, 142],
    join: [66, 100]
};
var HOLE_RADIUS = 7;          // inradius of the window, box units
var HOLE_ROUND = 3;           // corner rounding of the window, box units

function _raw(d) {
    switch (d) {
    case 0:
        return _superellipse(50, 80, 32, 62, 2.6, 270, 120);
    case 1:
        return _join(_line([24, 46], [58, 20], 12), _line([58, 20], [58, 142], 40));
    case 2: {
        var a = _arc(50, 50, 30, 32, 180, 400, 50);
        var e = a[a.length - 1];
        return _join(a, _line(e, [20, 142], 30), _line([20, 142], [82, 142], 20));
    }
    case 3:
        return _join(_arc(48, 50, 30, 32, 200, 450, 60), _arc(48, 112, 32, 30, 270, 520, 60));
    case 4:
        return _join(_line(FOUR.foot, FOUR.top, 40), _line(FOUR.top, FOUR.left, 30), _line(FOUR.left, FOUR.right, 20));
    case 5:
        return _join(
            _line([80, 20], [28, 20], 16),
            _line([28, 20], [24, 70], 16),
            _arc(47, 100, 33, 40, 225, 520, 70)
        );
    case 6:
        return _six();
    case 7:
        return _join(_line([18, 20], [82, 20], 20), _line([82, 20], [40, 142], 50));
    case 8:
        return _join(_arc(50, 50, 30, 32, 90, 450, 70), _arc(50, 112, 32, 30, 270, 630, 70));
    default: // 9
        return _rot180(_six());
    }
}

function _fit(pts) {
    var sx = (BOX_W - 2 * INSET) / (BOX_W - 2 * RAW_INSET);
    var sy = (BOX_H - 2 * INSET) / (BOX_H - 2 * RAW_INSET);
    var out = [];
    for (var i = 0; i < pts.length; i++)
        out.push([INSET + (pts[i][0] - RAW_INSET) * sx, INSET + (pts[i][1] - RAW_INSET) * sy]);
    return out;
}

function _resample(pts, count) {
    var cum = [0];
    for (var i = 1; i < pts.length; i++) {
        var dx = pts[i][0] - pts[i - 1][0], dy = pts[i][1] - pts[i - 1][1];
        cum.push(cum[i - 1] + Math.sqrt(dx * dx + dy * dy));
    }
    var total = cum[cum.length - 1];
    var out = [];
    var seg = 1;
    for (var k = 0; k < count; k++) {
        var target = total * k / (count - 1);
        while (seg < cum.length - 1 && cum[seg] < target)
            seg++;
        var span = cum[seg] - cum[seg - 1];
        var f = span > 0 ? (target - cum[seg - 1]) / span : 0;
        out.push([
            pts[seg - 1][0] + (pts[seg][0] - pts[seg - 1][0]) * f,
            pts[seg - 1][1] + (pts[seg][1] - pts[seg - 1][1]) * f
        ]);
    }
    return out;
}

// Flat array [x0, y0, x1, y1, ...] of K points for digit d (0-9).
function glyph(d) {
    d = Math.max(0, Math.min(9, Math.floor(d)));
    if (_cache[d] === undefined) {
        var pts = _resample(_fit(_raw(d)), K);
        var flat = [];
        for (var i = 0; i < pts.length; i++) {
            flat.push(pts[i][0]);
            flat.push(pts[i][1]);
        }
        _cache[d] = flat;
    }
    return _cache[d];
}

// Rounded polygon: every corner is replaced by a short quadratic curve. pts is [[x, y], ...].
function _roundPolygon(pts, radius, steps) {
    var n = pts.length, out = [];
    for (var i = 0; i < n; i++) {
        var p = pts[(i + n - 1) % n], c = pts[i], q = pts[(i + 1) % n];
        var d1 = Math.sqrt((p[0] - c[0]) * (p[0] - c[0]) + (p[1] - c[1]) * (p[1] - c[1]));
        var d2 = Math.sqrt((q[0] - c[0]) * (q[0] - c[0]) + (q[1] - c[1]) * (q[1] - c[1]));
        var r = Math.min(radius, d1 / 2, d2 / 2);
        var a = [c[0] + (p[0] - c[0]) * r / d1, c[1] + (p[1] - c[1]) * r / d1];
        var b = [c[0] + (q[0] - c[0]) * r / d2, c[1] + (q[1] - c[1]) * r / d2];
        for (var k = 0; k <= steps; k++) {
            var t = k / steps, u = 1 - t;
            out.push([u * u * a[0] + 2 * u * t * c[0] + t * t * b[0], u * u * a[1] + 2 * u * t * c[1] + t * t * b[1]]);
        }
    }
    return out;
}

var _hole = null;

// The window inside the 4: {cx, cy, pts}. (cx, cy) is the centre of the triangle's incircle in box
// units; pts is a flat [x0, y0, ...] outline of the window relative to that centre.
function fourHole() {
    if (_hole === null) {
        var t = _fit([FOUR.top, FOUR.left, FOUR.join]);
        var T = t[0], L = t[1], J = t[2];
        var a = Math.sqrt((T[0] - L[0]) * (T[0] - L[0]) + (T[1] - L[1]) * (T[1] - L[1]));   // hypotenuse
        var b = Math.sqrt((L[0] - J[0]) * (L[0] - J[0]) + (L[1] - J[1]) * (L[1] - J[1]));
        var c = Math.sqrt((T[0] - J[0]) * (T[0] - J[0]) + (T[1] - J[1]) * (T[1] - J[1]));
        var per = a + b + c;
        // incentre = weighted mean of the vertices (weights: length of the opposite side)
        var cx = (T[0] * b + L[0] * c + J[0] * a) / per;
        var cy = (T[1] * b + L[1] * c + J[1] * a) / per;
        var r = (b + c - a) / 2;                       // right angle at J
        var k = HOLE_RADIUS / r;
        var tri = [T, L, J].map(function (v) { return [(v[0] - cx) * k, (v[1] - cy) * k]; });
        var rounded = _roundPolygon(tri, HOLE_ROUND, 5);
        var flat = [];
        for (var i = 0; i < rounded.length; i++) {
            flat.push(rounded[i][0]);
            flat.push(rounded[i][1]);
        }
        _hole = { cx: cx, cy: cy, pts: flat };
    }
    return _hole;
}

// 1 for digits that need the window drawn on top, 0 otherwise.
function holeOf(d) {
    return Math.floor(d) === 4 ? 1 : 0;
}

// Linear blend of two flat point arrays. t may overshoot 0..1 for a springy feel.
function blend(a, b, t) {
    var out = new Array(a.length);
    for (var i = 0; i < a.length; i++)
        out[i] = a[i] + (b[i] - a[i]) * t;
    return out;
}

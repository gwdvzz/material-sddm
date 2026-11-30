.pragma library

// Radial shape catalogue for the profile morph.
//
// A shape is a set of N radii sampled at equal angles around the centre.
// Morphing between two shapes is a pairwise interpolation of the radii, so the
// transition cost per frame is N multiply-adds. All shapes are built once,
// smoothed (which rounds every corner), and normalised so that they have a
// similar visual weight and stay inside the unit circle.

var N = 96;
var TWO_PI = Math.PI * 2;

var _shapes = null;

function _smooth(r, passes) {
    var cur = r.slice();
    var kernel = [1, 4, 6, 4, 1];
    for (var p = 0; p < passes; p++) {
        var next = new Array(N);
        for (var i = 0; i < N; i++) {
            var s = 0;
            for (var k = -2; k <= 2; k++)
                s += cur[(i + k + N) % N] * kernel[k + 2];
            next[i] = s / 16;
        }
        cur = next;
    }
    return cur;
}

function _normalise(r) {
    var sq = 0, max = 0;
    for (var i = 0; i < N; i++) {
        sq += r[i] * r[i];
        if (r[i] > max) max = r[i];
    }
    var rms = Math.sqrt(sq / N);
    var scale = 0.84 / rms;
    if (max * scale > 0.97)
        scale = 0.97 / max;
    var out = new Array(N);
    for (var j = 0; j < N; j++)
        out[j] = r[j] * scale;
    return out;
}

// lift (0..1) pulls every radius part of the way towards the mean radius. It keeps
// the narrow parts of pointy shapes wide enough that the avatar disk always sits
// inside the container with a visible rim.
function _build(fn, passes, lift) {
    var r = new Array(N);
    for (var i = 0; i < N; i++)
        r[i] = fn(i * TWO_PI / N);
    r = _smooth(r, passes);
    if (lift) {
        var mean = 0;
        for (var j = 0; j < N; j++) mean += r[j];
        mean /= N;
        for (var k = 0; k < N; k++) r[k] = r[k] + lift * (mean - r[k]);
    }
    return _normalise(r);
}

function _polygon(sides, rotation) {
    var apothem = Math.cos(Math.PI / sides);
    var wedge = TWO_PI / sides;
    return function (t) {
        var a = (((t - rotation) % wedge) + wedge) % wedge - wedge / 2;
        return apothem / Math.cos(a);
    };
}

function _superellipse(a, b, n, rotation) {
    return function (t) {
        var c = Math.abs(Math.cos(t - rotation)), s = Math.abs(Math.sin(t - rotation));
        return Math.pow(Math.pow(c / a, n) + Math.pow(s / b, n), -1 / n);
    };
}

function _petals(base, amp, count, sharp, phase) {
    return function (t) {
        var v = 0.5 + 0.5 * Math.cos(count * (t - (phase || 0)));
        return base + amp * Math.pow(v, sharp);
    };
}

function _egg(base, amp, sharp, phase) {
    return function (t) {
        var v = 0.5 + 0.5 * Math.cos(t - phase);
        return base + amp * Math.pow(v, sharp);
    };
}

function _make() {
    var list = [];
    list.push(_build(function () { return 1; }, 0));                                          // circle
    list.push(_build(_petals(0.90, 0.10, 9, 1.0, 0), 1));                                      // cookie 9
    list.push(_build(_superellipse(1, 1, 4.2, 0.35), 2));                                      // soft square, tilted
    list.push(_build(_petals(0.66, 0.34, 4, 1.0, 0.0), 2, 0.1));                                 // clover
    list.push(_build(_egg(0.68, 0.32, 1.3, -0.9), 1, 0.1));                                      // leaf / egg
    list.push(_build(_petals(0.80, 0.20, 8, 1.6, 0.2), 2));                                    // sunny
    list.push(_build(_superellipse(1, 0.76, 3.0, -0.45), 1));                                 // slanted pill
    list.push(_build(_petals(0.68, 0.32, 6, 0.85, 0.0), 2));                                   // flower
    list.push(_build(_polygon(5, -Math.PI / 2), 8));                                           // soft pentagon
    list.push(_build(_polygon(3, Math.PI / 2 - 0.35), 10, 0.3));                               // soft triangle
    return list;
}

function count() {
    if (_shapes === null) _shapes = _make();
    return _shapes.length;
}

function shape(i) {
    if (_shapes === null) _shapes = _make();
    return _shapes[((i % _shapes.length) + _shapes.length) % _shapes.length];
}

// Flat polygon [x0, y0, ...] for a blend between shape a and shape b.
// radius: outer radius in pixels, cx/cy: centre, spin: extra rotation in radians,
// t: blend factor (may overshoot slightly for a springy feel).
function polygon(a, b, t, radius, cx, cy, spin) {
    var ra = shape(a), rb = shape(b);
    var out = new Array(N * 2);
    for (var i = 0; i < N; i++) {
        var r = (ra[i] + (rb[i] - ra[i]) * t) * radius;
        var ang = i * TWO_PI / N + spin;
        out[i * 2] = cx + r * Math.cos(ang);
        out[i * 2 + 1] = cy + r * Math.sin(ang);
    }
    return out;
}

// ---- small shapes (password dots) --------------------------------------------------------
// A 16 px dot does not need 96 points: every COARSE_STEP-th radius of the smoothed shape is
// enough (48 points), which keeps many morphing dots cheap.

var COARSE_STEP = 2;
var _coarse = {};

function radii(i) {
    var idx = ((i % count()) + count()) % count();
    if (_coarse[idx] === undefined) {
        var full = shape(idx), out = [];
        for (var k = 0; k < N; k += COARSE_STEP)
            out.push(full[k]);
        _coarse[idx] = out;
    }
    return _coarse[idx];
}

function blendRadii(a, b, t) {
    var out = new Array(a.length);
    for (var i = 0; i < a.length; i++)
        out[i] = a[i] + (b[i] - a[i]) * t;
    return out;
}

// Flat polygon [x0, y0, ...] from a radii array (as returned by radii()/blendRadii()).
function points(r, radius, cx, cy, spin) {
    var n = r.length, out = new Array(n * 2);
    for (var i = 0; i < n; i++) {
        var ang = i * TWO_PI / n + spin;
        out[i * 2] = cx + r[i] * radius * Math.cos(ang);
        out[i * 2 + 1] = cy + r[i] * radius * Math.sin(ang);
    }
    return out;
}

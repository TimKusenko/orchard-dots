.pragma library

// Reine Config-Logik (ohne QML-Abhängigkeiten, testbar mit Node).

var LEVELS = ["sparsam", "ausgewogen", "voll"];

function defaults() {
    return {
        performance: "ausgewogen",
        appearance: { mode: "dark", accent: "#0A84FF", radius: 14, font: "Inter", fontSize: 13 },
        modules: { bar: "apple", dock: "apple", launcher: "spotlight", controlCenter: "apple", wallpaperPicker: "carousel" },
        paths: { wallpapers: "~/Pictures/Wallpapers" }
    };
}

function _isObject(v) {
    return v !== null && typeof v === "object" && !Array.isArray(v);
}

// Tiefes Zusammenführen: nur Schlüssel aus base, nur gleicher Typ; base bleibt unverändert.
function merge(base, override) {
    var out = {};
    var ov = _isObject(override) ? override : {};
    for (var k in base) {
        if (!Object.prototype.hasOwnProperty.call(base, k)) continue;
        var b = base[k];
        var has = Object.prototype.hasOwnProperty.call(ov, k);
        var o = has ? ov[k] : undefined;
        if (_isObject(b)) {
            out[k] = merge(b, _isObject(o) ? o : {});
        } else if (Array.isArray(b)) {
            out[k] = Array.isArray(o) ? o.slice() : b.slice();
        } else if (has && o !== null && typeof o === typeof b) {
            out[k] = o;
        } else {
            out[k] = b;
        }
    }
    return out;
}

function resolve(text) {
    var parsed;
    try {
        parsed = JSON.parse(text);
    } catch (e) {
        return defaults();
    }
    if (!_isObject(parsed)) return defaults();
    var cfg = merge(defaults(), parsed);
    if (LEVELS.indexOf(cfg.performance) < 0) cfg.performance = "ausgewogen";
    return cfg;
}

function profile(level) {
    if (level === "sparsam") return { blur: false, shadows: false, shaderTransitions: false, animScale: 0.6 };
    if (level === "voll") return { blur: true, shadows: true, shaderTransitions: true, animScale: 1.0 };
    return { blur: true, shadows: false, shaderTransitions: false, animScale: 1.0 };
}

function palette(mode) {
    if (mode === "light") return { bg: "#F2F2F7", surface: "#FFFFFF", text: "#000000", secondary: "#6C6C70" };
    return { bg: "#1C1C1E", surface: "#2C2C2E", text: "#FFFFFF", secondary: "#98989D" };
}

function durations(animScale) {
    return {
        short: Math.round(150 * animScale),
        normal: Math.round(250 * animScale),
        long: Math.round(400 * animScale)
    };
}

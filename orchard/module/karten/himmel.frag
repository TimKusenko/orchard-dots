#version 440
// Orchard – lebendiger Wetterhimmel in einem einzigen Durchgang: Verlauf nach Tageszeit, ziehende Wolken,
// Regen, Schnee, Nebel, Sterne, Sonnenschein und Blitz. Abgerundete Ecken wie die Karte darunter.
// „zeit" zählt nur weiter, solange der Himmel sichtbar ist und sich bewegen darf (WetterHimmel.qml).
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 oben;
    vec4 unten;
    vec4 wolkeFarbe;
    vec2 groesse;   // px
    vec2 sonnePos;  // 0…1 in der Fläche
    float rund;     // Eckradius in px
    float zeit;     // s
    float wolken;   // 0…1
    float regen;
    float schnee;
    float nebel;
    float sterne;
    float sonne;
    float blitz;    // 0…1, kurz aufleuchtend
    float dichte;   // ruhig weniger Teilchen
};

float h21(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}
float rauschen(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), u.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), u.x), u.y);
}
float wolkig(vec2 p) {
    return rauschen(p) * 0.55 + rauschen(p * 2.03 + 7.1) * 0.3 + rauschen(p * 4.1 + 2.3) * 0.15;
}

void main() {
    vec2 p = qt_TexCoord0 * groesse;
    vec2 uv = qt_TexCoord0;
    float s = max(groesse.y, 60.0);
    vec3 c = mix(oben.rgb, unten.rgb, smoothstep(0.0, 1.0, uv.y));

    // Sterne: je Zelle höchstens einer, funkelt leicht.
    if (sterne > 0.01) {
        vec2 g = p / 13.0;
        vec2 id = floor(g);
        float h = h21(id);
        if (h > 0.9) {
            vec2 o = vec2(h21(id + 3.1), h21(id + 7.7)) * 0.7 + 0.15;
            float d = length(fract(g) - o) * 13.0;
            float funkeln = 0.55 + 0.45 * sin(zeit * (0.8 + h * 2.2) + h * 40.0);
            float r = 0.7 + (h - 0.9) * 9.0;
            c += vec3(1.0, 0.97, 0.9) * smoothstep(r + 0.9, r - 0.4, d) * funkeln * sterne * (1.0 - uv.y * 0.7);
        }
    }

    // Sonne: weicher Schein und langsam drehende Strahlen.
    if (sonne > 0.01) {
        vec2 d = p - sonnePos * groesse;
        float r = length(d) / s;
        float schein = exp(-r * 3.2) * 0.42 + exp(-r * 11.0) * 0.32;
        float winkel = atan(d.y, d.x);
        float strahlen = pow(0.5 + 0.5 * cos(winkel * 9.0 + zeit * 0.12), 5.0) * exp(-r * 2.4) * 0.16;
        c += vec3(1.0, 0.86, 0.58) * (schein + strahlen) * sonne;
    }

    // Wolken: zwei Schichten, die hintere zieht langsamer. Oben dichter als unten.
    if (wolken > 0.01) {
        for (int i = 0; i < 2; i++) {
            float fi = float(i);
            vec2 w = p / (s * (0.55 - fi * 0.15)) * vec2(0.55, 1.0) + vec2(zeit * (0.025 + 0.02 * fi), fi * 4.7);
            float n = wolkig(w);
            float oben_ = 1.0 - smoothstep(0.1, 1.05, uv.y) * 0.55;
            float schwelle = 1.0 - wolken * 0.72;
            float deck = smoothstep(schwelle - 0.12, schwelle + 0.22, n * oben_ + wolken * 0.12);
            vec3 wc = wolkeFarbe.rgb * (0.82 + 0.3 * n) + vec3(0.04) * (1.0 - uv.y);
            c = mix(c, wc, deck * (0.45 + 0.3 * fi));
        }
    }

    // Nebel: breite Schleier, die unten liegen und langsam treiben.
    if (nebel > 0.01) {
        float n = rauschen(vec2(p.x / s * 1.4 + zeit * 0.05, p.y / s * 4.0));
        float n2 = rauschen(vec2(p.x / s * 2.3 - zeit * 0.035, p.y / s * 6.0 + 3.0));
        float f = smoothstep(0.05, 0.95, uv.y) * (0.3 + 0.45 * n + 0.25 * n2);
        c = mix(c, wolkeFarbe.rgb * 0.92, clamp(f * nebel, 0.0, 0.6));
    }

    // Regen: schräge Striche in zwei Tiefen.
    if (regen > 0.01) {
        for (int i = 0; i < 2; i++) {
            float fi = float(i);
            vec2 rp = p;
            rp.x += rp.y * 0.16;
            float spalte = 6.0 + 5.0 * fi;
            float cx = floor(rp.x / spalte);
            float h = h21(vec2(cx, fi * 13.0 + 1.0));
            if (h < regen * dichte * 0.85) {
                float tempo = (300.0 + 160.0 * h) * (1.0 - fi * 0.35);
                float lang = 10.0 + 9.0 * h - fi * 3.0;
                float bahn = groesse.y * 0.55 + 30.0 + h * 90.0;
                float y = mod(rp.y - zeit * tempo + h * 517.0, bahn);
                float ax = abs(fract(rp.x / spalte) - 0.5) * spalte;
                float strich = smoothstep(1.0, 0.25, ax) * smoothstep(0.0, lang * 0.7, y) * step(y, lang);
                c = mix(c, vec3(0.82, 0.9, 1.0), strich * (0.5 - fi * 0.18));
            }
        }
    }

    // Schnee: runde Flocken, die pendelnd fallen.
    if (schnee > 0.01) {
        for (int i = 0; i < 2; i++) {
            float fi = float(i);
            float zelle = 26.0 - fi * 9.0;
            vec2 g = p / zelle;
            g.y -= zeit * (0.45 + 0.3 * fi);
            g.x += sin(g.y * 0.9 + zeit * 0.7 + fi * 2.0) * 0.25;
            vec2 id = floor(g);
            float h = h21(id + fi * 7.0);
            if (h < schnee * dichte * (0.42 - fi * 0.12)) {
                vec2 o = vec2(h21(id + 1.3), h21(id + 2.9)) * 0.6 + 0.2;
                float d = length(fract(g) - o) * zelle;
                float r = 1.1 + 1.6 * h - fi * 0.4;
                c = mix(c, vec3(1.0), smoothstep(r + 0.8, r - 0.6, d) * (0.85 - fi * 0.3));
            }
        }
    }

    // Blitz: der ganze Himmel leuchtet kurz auf.
    c = mix(c, vec3(0.9, 0.93, 1.0), blitz * 0.5 * (1.0 - uv.y * 0.4));

    // Abgerundetes Rechteck mit weicher Kante
    vec2 hb = groesse * 0.5;
    vec2 q = abs(p - hb) - (hb - vec2(rund));
    float sd = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - rund;
    float a = clamp(0.5 - sd, 0.0, 1.0);
    fragColor = vec4(c * a, a) * qt_Opacity;
}

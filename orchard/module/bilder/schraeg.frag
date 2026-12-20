#version 440
// Orchard – Bild als schräg geschnittene, abgerundete Karte. Ein Durchgang, keine Zwischenebene.
// Übersetzen: qsb --glsl "300 es,330" -o schraeg.frag.qsb schraeg.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float radius;
    float schraege;  // so weit ragt die obere Kante nach rechts
    float randBreite;
    vec2 groesse;
    vec2 bildMass;
    vec4 rand;
    vec4 leer;       // Farbe, solange das Bild lädt
    float da;        // 0…1: Bild eingeblendet
    float dunkel;    // 0…1: abgedunkelt
    float nah;       // 1 = Ausschnitt wie das ganze Bild, größer = herangeholt
};
layout(binding = 1) uniform sampler2D bild;

// Abstand zu einem Parallelogramm (halbe Breite, halbe Höhe, halbe Schräge).
float parallelogramm(vec2 p, float b, float h, float s) {
    vec2 e = vec2(s, h);
    float e2 = s * s + h * h;
    p = p.y < 0.0 ? -p : p;
    vec2 w = p - e;
    w.x -= clamp(w.x, -b, b);
    vec2 d = vec2(dot(w, w), -w.y);
    float k = p.x * e.y - p.y * e.x;
    p = k < 0.0 ? -p : p;
    vec2 v = p - vec2(b, 0.0);
    v -= e * clamp(dot(v, e) / e2, -1.0, 1.0);
    d = min(d, vec2(dot(v, v), b * h - abs(k)));
    return sqrt(d.x) * sign(-d.y);
}

void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * groesse;
    float h = groesse.y * 0.5;
    float b = (groesse.x - schraege) * 0.5;
    float neigung = -schraege * 0.5 / h;
    float r = min(radius, min(h, b) * 0.9);
    float hr = h - r;
    float d = parallelogramm(p, b - r * sqrt(1.0 + neigung * neigung), hr, neigung * hr) - r;
    float form = clamp(0.5 - d, 0.0, 1.0);
    if (form <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }
    // Füllend zuschneiden, Mitte auf Mitte.
    float mass = max(groesse.x / max(bildMass.x, 1.0), groesse.y / max(bildMass.y, 1.0)) * nah;
    vec3 f = mix(leer.rgb, texture(bild, p / (bildMass * mass) + 0.5).rgb, da);
    f *= 1.0 - dunkel;
    // Feine Lichtkante oben, darüber der farbige Rand der Auswahl.
    float kante = smoothstep(-1.6, -0.4, d);
    f = mix(f, vec3(1.0), kante * 0.30 * (0.35 + 0.65 * (1.0 - qt_TexCoord0.y)));
    f = mix(f, rand.rgb, rand.a * smoothstep(-randBreite - 0.5, -randBreite + 0.5, d));
    fragColor = vec4(f, 1.0) * form * qt_Opacity;
}

#version 440
#extension GL_GOOGLE_include_directive : enable
// Orchard – Glas: zeigt das weichgezeichnete Hintergrundbild und bricht es am Rand wie eine Linse.
// Ein Durchgang. Nach Änderungen neu übersetzen: dev/shader.sh
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float radius;
    float randBreite;
    float brechung;
    vec2 groesse;   // ganzes Element
    vec2 polster;   // Platz für die runden Übergänge am Bildschirmrand
    vec2 haft;
    vec2 ort;
    vec2 schirm;
    vec2 bildMass;  // Größe des kleinen Bildes in Punkten
    vec4 toenung;
    vec4 farbton;   // a = Stärke
    float glanz;
    float saettigung;
    float offen;    // 1 = Glas Plus: Mitte durchlässig, dort zeichnet Hyprland die Fenster dahinter weich
    float dunkel;
};
layout(binding = 1) uniform sampler2D bild;

#include "form.glsl"

// Weiche Vergrößerung (kubisch, vier Zugriffe): das kleine Bild bekommt keine Kästchen.
vec3 weich(vec2 uv) {
    vec2 st = clamp(uv, 0.0, 1.0) * bildMass - 0.5;
    vec2 i = floor(st), f = st - i;
    vec2 f2 = f * f, f3 = f2 * f;
    vec2 w0 = (1.0 - f) * (1.0 - f) * (1.0 - f) / 6.0;
    vec2 w1 = (4.0 - 6.0 * f2 + 3.0 * f3) / 6.0;
    vec2 w3 = f3 / 6.0;
    vec2 g0 = w0 + w1, g1 = 1.0 - g0;
    vec2 h0 = (i - 0.5 + w1 / g0) / bildMass;
    vec2 h1 = (i + 1.5 + w3 / g1) / bildMass;
    return g0.y * (g0.x * texture(bild, h0).rgb + g1.x * texture(bild, vec2(h1.x, h0.y)).rgb)
         + g1.y * (g0.x * texture(bild, vec2(h0.x, h1.y)).rgb + g1.x * texture(bild, h1).rgb);
}

void main() {
    vec3 ton = rein(toenung), akzent = rein(farbton);
    vec2 mitte = groesse * 0.5;
    vec2 halb = mitte - polster;
    vec2 p = qt_TexCoord0 * groesse - mitte;
    float r = min(radius, min(halb.x, halb.y));
    float d = kante(p, halb, r, haft);
    float form = clamp(0.5 - d, 0.0, 1.0);
    if (form <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }

    vec2 e = vec2(0.75, 0.0);
    vec2 n = vec2(kante(p + e.xy, halb, r, haft) - kante(p - e.xy, halb, r, haft),
                  kante(p + e.yx, halb, r, haft) - kante(p - e.yx, halb, r, haft));
    n = length(n) > 0.0001 ? normalize(n) : vec2(0.0);
    float t = clamp(1.0 + d / max(randBreite, 1.0), 0.0, 1.0);
    float biegung = t * t * t * brechung;
    vec2 uv = (ort + p + mitte - n * biegung) / schirm;

    vec3 farbe = weich(uv);
    if (biegung > 1.0) { // Farbsaum nur, wo wirklich gebrochen wird
        vec2 saum = n * biegung * 0.04 / schirm;
        farbe.r = weich(uv - saum).r;
        farbe.b = weich(uv + saum).b;
    }
    float grau = dot(farbe, vec3(0.2126, 0.7152, 0.0722));
    farbe = max(mix(vec3(grau), farbe, saettigung), 0.0);
    // Sehr helle Stellen nehmen die Akzentfarbe an; abgedunkelt wirkt blasses Gelb sonst grün.
    farbe = mix(farbe, akzent, dunkel * smoothstep(0.7, 0.95, dot(farbe, vec3(0.2126, 0.7152, 0.0722))) * 0.5);
    farbe = mix(farbe, ton, toenung.a);
    farbe = mix(farbe, akzent, farbton.a);
    // Text bleibt überall lesbar: dunkles Glas wird nie zu hell, helles nie zu dunkel.
    float l = dot(farbe, vec3(0.2126, 0.7152, 0.0722));
    farbe = dunkel > 0.5 ? farbe * mix(1.0, min(1.0, 0.44 / max(l, 0.001)), 0.7)
                         : mix(farbe, vec3(1.0), clamp((0.66 - l) / max(1.0 - l, 0.001), 0.0, 1.0) * 0.92);

    float zu = 1.0 - offen * (1.0 - 0.75 * t * t);
    vec4 f = mix(vec4(mix(ton, akzent, farbton.a), 1.0) * max(toenung.a, 0.22), vec4(farbe, 1.0), zu);

    // Licht von schräg oben: heller Schein im oberen Teil, klare Kante, weicher Innenrand.
    float hoehe = clamp((p.y + halb.y) / max(2.0 * halb.y, 1.0), 0.0, 1.0);
    float schein = (1.0 - smoothstep(0.0, 0.55, hoehe)) * mix(0.10, 0.07, dunkel);
    float licht = dot(n, normalize(vec2(-0.5, -0.86)));
    float seite = 0.22 + 0.78 * max(licht, 0.0) + 0.38 * max(-licht, 0.0);
    float linie = smoothstep(-1.7, -0.4, d) * seite * mix(0.95, 0.62, dunkel);
    float innen = t * t * t * t * seite * mix(0.28, 0.16, dunkel);
    float hell = clamp((schein + linie + innen) * glanz, 0.0, 1.0);
    f = mix(f, vec4(1.0), hell);

    fragColor = clamp(f, 0.0, 1.0) * form * qt_Opacity;
}

#version 440
// Orchard – Glas: bricht das weichgezeichnete Hintergrundbild am Rand einer abgerundeten Fläche.
// Ein Durchgang, höchstens drei Texturzugriffe. Nach Änderungen neu übersetzen: dev/shader.sh
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float radius;
    float randBreite;
    float brechung;
    vec2 groesse;
    vec2 ort;
    vec2 schirm;
    vec4 toenung;
    vec4 glanz;
    float offen; // 1 = Glas Plus: Mitte durchlässig, dort zeichnet Hyprland die Fenster dahinter weich
};
layout(binding = 1) uniform sampler2D bild;

float kante(vec2 p, vec2 halb, float r) {
    vec2 q = abs(p) - halb + r;
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}

void main() {
    vec2 halb = groesse * 0.5;
    vec2 p = qt_TexCoord0 * groesse - halb;
    float r = min(radius, min(halb.x, halb.y));
    float d = kante(p, halb, r);
    float form = clamp(0.5 - d, 0.0, 1.0);

    // Richtung nach außen; zum Rand hin wird das Bild wie in einer Linse nach innen gezogen.
    vec2 e = vec2(0.75, 0.0);
    vec2 n = vec2(kante(p + e.xy, halb, r) - kante(p - e.xy, halb, r),
                  kante(p + e.yx, halb, r) - kante(p - e.yx, halb, r));
    n = length(n) > 0.0001 ? normalize(n) : vec2(0.0);
    float t = clamp(1.0 + d / max(randBreite, 1.0), 0.0, 1.0);
    float biegung = t * t * t * brechung;
    vec2 uv = (ort + p + halb - n * biegung) / schirm;
    vec2 saum = n * biegung * 0.07 / schirm;

    vec3 farbe = vec3(texture(bild, clamp(uv - saum, 0.0, 1.0)).r,
                      texture(bild, clamp(uv, 0.0, 1.0)).g,
                      texture(bild, clamp(uv + saum, 0.0, 1.0)).b);
    float grau = dot(farbe, vec3(0.2126, 0.7152, 0.0722));
    farbe = mix(vec3(grau), farbe, 1.25);
    farbe = mix(farbe, toenung.rgb, toenung.a);

    float zu = 1.0 - offen * (1.0 - 0.7 * t * t);
    vec4 f = mix(vec4(toenung.rgb, 1.0) * toenung.a, vec4(farbe, 1.0), zu);

    // Lichtkante: oben links und unten rechts heller, wie eine Lichtquelle von schräg oben.
    float licht = abs(dot(n, normalize(vec2(-0.6, -0.8))));
    float saumLinie = smoothstep(-1.8, -0.4, d) * (0.25 + 0.75 * licht);
    f = mix(f, vec4(glanz.rgb, 1.0), saumLinie * glanz.a);

    fragColor = clamp(f, 0.0, 1.0) * form * qt_Opacity;
}

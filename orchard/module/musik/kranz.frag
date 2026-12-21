#version 440
// Orchard – Klangkranz: 64 runde Balken im Kreis, gespiegelt aus 32 Werten (Bass unten, Höhen oben).
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 w0;
    vec4 w1;
    vec4 w2;
    vec4 w3;
    vec4 w4;
    vec4 w5;
    vec4 w6;
    vec4 w7;
    vec4 farbe;
    vec2 groesse;
    float innen; // Abstand der Balken von der Mitte in px
    float lang;  // größte Länge in px
    float dicke; // Balkenbreite in px
};
float wert(int k) {
    int g = k / 4, e = k - g * 4;
    vec4 v = g == 0 ? w0 : g == 1 ? w1 : g == 2 ? w2 : g == 3 ? w3 : g == 4 ? w4 : g == 5 ? w5 : g == 6 ? w6 : w7;
    return e == 0 ? v.x : e == 1 ? v.y : e == 2 ? v.z : v.w;
}
void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * groesse;
    float r = length(p);
    float t = atan(p.x, p.y) / 6.2831853 + 0.5; // 0 und 1 oben, 0.5 unten
    float n = 64.0;
    float stelle = t * n;
    int i = int(floor(stelle));
    int k = i < 32 ? 31 - i : i - 32;
    k = clamp(k, 0, 31);
    float v = clamp(wert(k), 0.0, 1.0);
    float dx = (fract(stelle) - 0.5) * 6.2831853 * r / n;
    float r1 = innen + max(dicke * 0.2, lang * v);
    float d = length(vec2(dx, r - clamp(r, innen, r1))) - dicke * 0.5;
    float a = clamp(0.5 - d, 0.0, 1.0) * (0.5 + 0.5 * v);
    fragColor = farbe * a * qt_Opacity;
}

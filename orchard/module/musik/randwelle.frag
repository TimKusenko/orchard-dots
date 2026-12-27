#version 440
// Orchard – fließende Wellen am Bildschirmrand, in einem einzigen Durchgang.
// Drei überlagerte, weiche Kurven in Akzentfarben wandern gegeneinander und schwellen mit dem Spektrum an
// (Bass in der Mitte, Höhen nach außen); ohne Musik wogen sie leise. Stil 1: ein ruhiges Lichtband ohne Kurven.
// seite: 0 = unten, 1 = links, 2 = rechts. Alles in Bildpunkten gerechnet, damit es auf jeder Breite gleich aussieht.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 farbeA;
    vec4 farbeB;
    vec4 farbeC;
    vec4 baender0;  // Bänder 0–3 (tief)
    vec4 baender1;  // Bänder 4–7 (hoch)
    vec2 groesse;   // px
    float zeit;     // s
    float seite;
    float stil;     // 0 Wellen, 1 Lichtband
    float staerke;  // 0…1
};

float band(float u) {
    // gespiegelt: Mitte = Bass, außen = Höhen, weich zwischen den acht Bändern
    float m = clamp(abs(u - 0.5) * 2.0, 0.0, 1.0) * 7.0;
    float b[8] = float[8](baender0.x, baender0.y, baender0.z, baender0.w, baender1.x, baender1.y, baender1.z, baender1.w);
    int i = int(floor(m));
    int j = min(i + 1, 7);
    return mix(b[i], b[j], smoothstep(0.0, 1.0, fract(m)));
}

vec4 ueber(vec4 unten, vec3 farbe, float a) {
    // „over“ mit vormultipliziertem Alpha
    a = clamp(a, 0.0, 1.0);
    return vec4(farbe * a + unten.rgb * (1.0 - a), a + unten.a * (1.0 - a));
}

void main() {
    vec2 p = qt_TexCoord0;
    float u, v, laenge, tiefe;
    if (seite < 0.5) {
        u = p.x; v = 1.0 - p.y; laenge = groesse.x; tiefe = groesse.y;
    } else if (seite < 1.5) {
        u = p.y; v = p.x; laenge = groesse.y; tiefe = groesse.x;
    } else {
        u = p.y; v = 1.0 - p.x; laenge = groesse.y; tiefe = groesse.x;
    }
    float w = u * laenge;              // px entlang des Rands
    float ende = sin(3.14159265 * u);   // an den Enden ausblenden
    ende = ende * ende * (3.0 - 2.0 * ende);
    float e = pow(clamp(band(u), 0.0, 1.0), 0.6); // leise Musik spürbar anheben
    float px = v * tiefe;               // px vom Rand

    vec4 farbe = vec4(0.0);
    if (stil > 0.5) {
        // Lichtband: weiches Leuchten vom Rand her, das mit der Musik atmet und langsam die Farbe wechselt
        float weite = 6.0 + 0.55 * tiefe * (0.25 + 0.75 * e);
        float a = exp(-px / weite) * (0.3 + 0.6 * e) * ende;
        float t = 0.5 + 0.5 * sin(w / 260.0 - zeit * 0.35);
        vec3 c = mix(farbeA.rgb, mix(farbeB.rgb, farbeC.rgb, t), 0.5 + 0.5 * sin(zeit * 0.2 + w / 500.0));
        farbe = ueber(farbe, c, a);
    } else {
        for (int k = 2; k >= 0; k--) {
            float fk = float(k);
            // zwei Sinus je Welle mit verschiedenen Längen und Richtungen: wirkt fließend, nie wie Balken
            float s1 = sin(w / (110.0 + 45.0 * fk) + zeit * (0.8 + 0.3 * fk) + fk * 2.1);
            float s2 = sin(w / (61.0 + 23.0 * fk) - zeit * (1.1 - 0.25 * fk) + fk * 0.7);
            float form = 0.5 + 0.36 * s1 + 0.14 * s2;           // 0…1
            // auch leise sichtbares Wogen; mit Musik bis fast an den oberen Rand des Streifens
            float ruhe = (0.3 + 0.06 * fk) * (0.45 + 0.55 * form);
            float laut = (1.25 - 0.2 * fk) * e * (0.35 + 0.65 * form);
            float hoch = min(0.96, (ruhe + laut) * (0.35 + 0.65 * ende));
            float kamm = hoch * tiefe * (0.55 + 0.45 * staerke);
            float d = px - kamm;                                // < 0: unter der Welle
            float innen = 1.0 - smoothstep(-1.5, 1.5, d);
            // gefüllte Fläche: am Rand kräftig, nach oben zum Kamm hin ausblendend
            float rel = clamp(px / max(kamm, 1.0), 0.0, 1.0);
            float koerper = innen * mix(0.58 - 0.08 * fk, 0.14, rel);
            float linie = exp(-d * d / 4.0) * (0.45 + 0.3 * e);
            vec3 c = k == 0 ? farbeA.rgb : (k == 1 ? farbeB.rgb : farbeC.rgb);
            farbe = ueber(farbe, c, (koerper + linie) * (0.3 + 0.7 * ende));
        }
    }
    fragColor = farbe * qt_Opacity * (0.6 + 0.4 * staerke);
}

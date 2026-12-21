#version 440
// Orchard – Zeitleiste: Gespieltes als Welle (ruht bei Pause flach), der Rest als ruhige Linie.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 farbe;
    vec4 rest;
    vec2 groesse;
    float stelle; // px, wo die Welle endet
    float hub;    // Ausschlag in px
    float phase;
    float welle;  // Wellenlänge in px
    float dicke;
    float luecke; // Abstand um den Griff
};
void main() {
    vec2 p = qt_TexCoord0 * groesse;
    float mitte = groesse.y * 0.5, h = dicke * 0.5;
    // Gespielter Teil: Abstand zur Sinuskurve, an den Enden sanft auslaufend.
    float x = clamp(p.x, h, max(h, stelle - luecke));
    float auslauf = smoothstep(0.0, 14.0, x) * smoothstep(0.0, 14.0, stelle - luecke - x);
    float k = 6.2831853 / welle;
    float y = mitte + hub * auslauf * sin(k * x - phase);
    float steig = hub * auslauf * k * cos(k * x - phase);
    float d1 = stelle - luecke > h ? length(vec2(p.x - x, (p.y - y) / sqrt(1.0 + steig * steig * step(abs(p.x - x), 0.01)))) - h : 1e3;
    // Rest: gerade Linie mit runden Enden.
    float x2 = clamp(p.x, stelle + luecke, groesse.x - h);
    float d2 = stelle + luecke < groesse.x - h ? length(vec2(p.x - x2, p.y - mitte)) - h * 0.8 : 1e3;
    vec4 f = farbe * clamp(0.5 - d1, 0.0, 1.0);
    f += rest * clamp(0.5 - d2, 0.0, 1.0) * (1.0 - f.a);
    fragColor = f * qt_Opacity;
}

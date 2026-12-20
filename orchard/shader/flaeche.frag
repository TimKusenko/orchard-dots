#version 440
#extension GL_GOOGLE_include_directive : enable
// Orchard – einfarbige Fläche, die am Bildschirmrand hängt (Schlicht und Weich).
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float radius;
    vec2 groesse;
    vec2 polster;
    vec2 haft;
    vec4 toenung;
    vec4 linie;
};
#include "form.glsl"
void main() {
    vec2 mitte = groesse * 0.5, halb = mitte - polster;
    float d = kante(qt_TexCoord0 * groesse - mitte, halb, min(radius, min(halb.x, halb.y)), haft);
    vec4 f = mix(vec4(toenung.rgb, 1.0) * toenung.a, vec4(linie.rgb, 1.0), smoothstep(-1.6, -0.6, d) * linie.a);
    fragColor = f * clamp(0.5 - d, 0.0, 1.0) * qt_Opacity;
}

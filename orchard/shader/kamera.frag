#version 440
// Kamera: Filter als Farbmatrix mit Versatz, dazu Spiegeln und eine leichte Vignette.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float spiegeln;
    float vignette;
    mat4 farbe;
    vec4 versatz;
};
layout(binding = 1) uniform sampler2D quelle;

void main() {
    vec2 p = qt_TexCoord0;
    if (spiegeln > 0.5)
        p.x = 1.0 - p.x;
    vec4 c = texture(quelle, p);
    vec3 r = clamp((farbe * vec4(c.rgb, 1.0)).rgb + versatz.rgb, 0.0, 1.0);
    float d = distance(qt_TexCoord0, vec2(0.5));
    r *= mix(1.0, smoothstep(0.9, 0.3, d), vignette);
    fragColor = vec4(r, 1.0) * qt_Opacity;
}

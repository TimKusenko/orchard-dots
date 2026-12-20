// Gemeinsame Form aller Flächen: abgerundetes Rechteck, das mit runden Übergängen an einem
// Bildschirmrand hängen kann. haft: Richtung zum Rand, (0,0) = frei schwebend.
float kasten(vec2 p, vec2 halb, float r) {
    vec2 q = abs(p) - halb + r;
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}
float kante(vec2 p, vec2 halb, float r, vec2 haft) {
    if (haft.x == 0.0 && haft.y == 0.0)
        return kasten(p, halb, r);
    float a = kasten(p - haft * r, halb + abs(haft) * r, r); // reicht über den Rand hinaus
    float b = dot(halb, abs(haft)) - dot(p, haft); // Abstand vom Bildschirmrand
    vec2 u = max(vec2(r) - vec2(a, b), 0.0);
    return max(r, min(a, b)) - length(u);
}
// Qt übergibt Farben mit der Deckkraft vormultipliziert; hier wird die reine Farbe gebraucht.
vec3 rein(vec4 f) {
    return f.a > 0.0 ? f.rgb / f.a : vec3(0.0);
}

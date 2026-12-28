#version 440
// The one material: a sheet of glass. Continuous corners, light from above, and an edge that
// brightens near the pointer. The window, the inspector and the selection are all made of it.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float corner;
    float rim;    // how much of its edge shows
    float sheen;  // reflection on the upper part
    float lamp;   // 0..1: the pointer is near
    float spin;   // where the light on the edge is, in turns
    float flash;  // and how bright
    vec2 size;
    vec2 at;      // the pointer, in pixels
    vec4 fill;    // colour and density, not premultiplied
    vec4 tint;
};
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void main() {
    vec2 p = qt_TexCoord0 * size, h = size * 0.5, c = p - h; float r = min(corner * 1.22, min(h.x, h.y));
    vec2 q = abs(c) - h + r, m = max(q, 0.0); float e = 2.5, n = pow(pow(m.x, e) + pow(m.y, e), 1.0 / e), d = n + min(max(q.x, q.y), 0.0) - r;
    float inside = 1.0 - smoothstep(-0.75, 0.25, d); if (inside <= 0.0) { fragColor = vec4(0.0); return; }
    vec2 g = n > 0.001 ? sign(c) * pow(m / max(n, 0.001), vec2(e - 1.0)) : (q.x > q.y ? vec2(sign(c.x), 0.0) : vec2(0.0, sign(c.y)));
    float near = lamp * exp(-dot(p - at, p - at) / 52000.0), y = p.y / size.y;
    vec3 col = fill.rgb; float a = fill.a;
    float light = sheen * (0.030 * exp(-y * 5.0) + 0.016 * (1.0 - smoothstep(0.0, 0.62, y + 0.42 * p.x / size.x))) + 0.016 * near * sheen;
    float up = 0.5 - 0.5 * g.y, line = smoothstep(-1.5, -0.6, d), turn = fract(atan(c.y, c.x) / 6.2831853 - spin);
    float edge = line * rim * (0.055 + 0.17 * up * up + 0.05 * (1.0 - up) * (0.5 - 0.5 * g.x)) + line * rim * near * 0.34 + line * flash * pow(max(0.0, 1.0 - abs(turn - 0.5) * 7.0), 2.0) * 0.75;
    float soft = rim * exp(d / 7.0) * 0.022 * (0.35 + up);
    vec3 hue = mix(vec3(1.0), tint.rgb, 0.35 + 0.4 * near); float add = light + edge + soft;
    vec3 o = col * a + hue * add; a = a + (1.0 - a) * add; o += (hash(p) - 0.5) / 200.0 * a; // grain, against bands
    fragColor = vec4(clamp(o, 0.0, 1.0), a) * inside * qt_Opacity;
}

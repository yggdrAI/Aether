#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf { mat4 qt_Matrix; float qt_Opacity; float p; float kind; float aspect; vec2 origin; vec2 dir; };
layout(binding = 1) uniform sampler2D from;
layout(binding = 2) uniform sampler2D to;
float hash(vec2 v) { v = fract(v * vec2(123.34, 456.21)); v += dot(v, v + 45.32); return fract(v.x * v.y); }
float noise(vec2 v) { vec2 i = floor(v), f = fract(v); f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
void main() {
    vec2 uv = qt_TexCoord0, sq = vec2(aspect, 1.0);
    int k = int(kind + 0.5);
    float m = p; // how much of the new wallpaper shows here
    if (k == 0) { // fade: dips to near-black halfway
        vec4 c = p < 0.5 ? texture(from, uv) : texture(to, uv);
        float s = abs(p * 2.0 - 1.0);
        fragColor = vec4(c.rgb * smoothstep(0.0, 1.0, s), 1.0) * qt_Opacity; return;
    } else if (k == 2) { // wipe, along dir
        float x = dot(uv - 0.5, dir) / (abs(dir.x) + abs(dir.y)) + 0.5;
        m = 1.0 - smoothstep(p * 1.16 - 0.16, p * 1.16, x);
    } else if (k == 3) { // wave
        float x = dot(uv - 0.5, dir) / (abs(dir.x) + abs(dir.y)) + 0.5, y = dot(uv, vec2(-dir.y, dir.x));
        x += sin(y * 13.0 + p * 7.0) * 0.045 + sin(y * 5.0 - p * 4.0) * 0.035;
        m = 1.0 - smoothstep(p * 1.24 - 0.12, p * 1.24 - 0.10, x);
    } else if (k == 4 || k == 5) { // grow from a point, or from the centre
        vec2 o = k == 5 ? vec2(0.5) : origin;
        float far = length((max(o, 1.0 - o)) * sq), d = length((uv - o) * sq);
        m = 1.0 - smoothstep(p * (far + 0.06) - 0.06, p * (far + 0.06), d);
        if (k == 4) m = 1.0 - smoothstep(p * (far + 0.004) - 0.004, p * (far + 0.004), d);
    } else if (k == 6) { // close in from the edges
        float far = length(sq * 0.5), d = length((uv - 0.5) * sq);
        m = smoothstep((1.0 - p) * (far + 0.06) - 0.06, (1.0 - p) * (far + 0.06), d);
    } else if (k == 7) { // slide, following the workspace
        vec2 a = uv + dir * p, b = a - dir;
        bool inside = all(greaterThanEqual(a, vec2(0))) && all(lessThanEqual(a, vec2(1)));
        fragColor = (inside ? texture(from, a) : texture(to, b)) * qt_Opacity; return;
    } else if (k == 8) { // dissolve
        float n = noise(uv * sq * 5.0) * 0.6 + noise(uv * sq * 17.0) * 0.3 + noise(uv * sq * 60.0) * 0.1;
        m = 1.0 - smoothstep(p * 1.2 - 0.1, p * 1.2, n * 0.9 + 0.1);
    }
    fragColor = mix(texture(from, uv), texture(to, uv), clamp(m, 0.0, 1.0)) * qt_Opacity;
}

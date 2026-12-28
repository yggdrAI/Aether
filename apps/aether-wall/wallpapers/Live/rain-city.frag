#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
// Every live wallpaper receives these: seconds running, and its size in pixels
layout(std140, binding = 0) uniform buf { mat4 qt_Matrix; float qt_Opacity; float time; vec2 res; };
float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float noise(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { float v = 0.0, a = 0.5; for (int i = 0; i < 4; i++) { v += a * noise(p); p = mat2(1.6, 1.2, -1.2, 1.6) * p; a *= 0.5; } return v; }
float grain(vec2 uv) { return (hash(uv * res * 0.731) - 0.5) / 160.0; } // hides banding in dark gradients
void main() {
    vec2 uv = qt_TexCoord0; float a = res.x / res.y, ground = 0.80;
    float wet = step(ground, uv.y);
    vec2 s = uv; if (wet > 0.5) { s.y = 2.0 * ground - uv.y; s.x += (noise(vec2(uv.x * 26.0, uv.y * 130.0 - time * 1.1)) - 0.5) * 0.014 * (uv.y - ground) * 12.0; }
    vec3 c = mix(vec3(0.012, 0.014, 0.022), vec3(0.11, 0.115, 0.15), pow(s.y / ground, 3.0));
    for (int i = 0; i < 4; i++) {
        float f = float(i) / 3.0, n = mix(34.0, 11.0, f), x = s.x * a * n * 0.55 + float(i) * 31.7, id = floor(x), lx = fract(x);
        float h = mix(0.30, 0.10, f) + (0.42 + 0.10 * f) * pow(hash(vec2(id, float(i) + 2.0)), 1.6), top = ground - h;
        float body = step(top, s.y) * step(0.03, lx) * step(lx, 0.97);
        vec2 g = vec2(lx * mix(5.0, 9.0, f), (s.y - top) * mix(95.0, 46.0, f)), cell = floor(g), w = fract(g);
        float on = step(0.80, hash(cell + id * 7.3 + float(i) * 3.1)), pane = smoothstep(0.18, 0.26, w.x) * smoothstep(0.82, 0.74, w.x) * smoothstep(0.25, 0.35, w.y) * smoothstep(0.80, 0.70, w.y);
        float blink = 0.75 + 0.25 * sin(time * 0.7 + hash(cell + id) * 40.0);
        float cool = step(0.86, hash(cell.yx + id)); // a few cold signs among white windows
        vec3 lamp = mix(vec3(0.92, 0.93, 0.96), vec3(0.42, 0.72, 1.0), cool);
        c = mix(c, vec3(mix(0.075, 0.010, f)) + vec3(0.03, 0.032, 0.045) * pow(s.y / ground, 4.0) * (1.0 - f), body);
        c += body * on * pane * lamp * blink * mix(0.16, 0.62, f);
    }
    c *= mix(1.0, 0.42 * exp(-(uv.y - ground) * 4.0) + 0.06, wet);
    for (int i = 0; i < 2; i++) {
        float k = float(i), sc = 70.0 + 60.0 * k; vec2 r = vec2((uv.x + uv.y * 0.05) * a * sc, uv.y * (2.2 + k) - time * (2.3 - 0.5 * k));
        float id = floor(r.x), y = fract(r.y + hash(vec2(id, k)) * 9.0), on = step(0.72, hash(vec2(id, floor(r.y + hash(vec2(id, k)) * 9.0))));
        c += on * smoothstep(0.42, 0.5, fract(r.x)) * smoothstep(0.62, 0.5, fract(r.x)) * smoothstep(0.86, 1.0, y) * vec3(0.10, 0.105, 0.12);
    }
    fragColor = vec4(c + grain(uv), 1.0) * qt_Opacity;
}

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
    vec2 uv = qt_TexCoord0, p = (uv - vec2(0.5, 1.15)) * vec2(res.x / res.y, 1.0);
    float an = time * 0.0016, v = 0.0; p = mat2(cos(an), -sin(an), sin(an), cos(an)) * p;
    float band = exp(-pow((p.x * 0.55 + p.y + 0.62) * 2.6, 2.0));
    v += band * (0.05 + 0.16 * pow(fbm(p * 3.2 + 4.0), 1.6));
    for (int i = 0; i < 3; i++) {
        float s = 26.0 + 34.0 * float(i); vec2 g = p * s, id = floor(g), f = fract(g) - 0.5;
        float r = hash(id + float(i) * 17.0), keep = step(0.80 - 0.22 * band, r);
        vec2 o = (vec2(hash(id + 3.1), hash(id + 8.7)) - 0.5) * 0.7; float d = length(f - o) / s * res.y;
        float tw = 0.72 + 0.28 * sin(time * (0.5 + r * 1.6) + r * 90.0);
        v += keep * tw * pow(hash(id + 1.7), 3.0) * (exp(-d * d * 0.7) + 0.06 * exp(-d * 0.42));
    }
    fragColor = vec4(vec3(0.018, 0.019, 0.024) + v * vec3(0.96, 0.97, 1.0) + 0.05 * pow(uv.y, 3.0) + grain(uv), 1.0) * qt_Opacity;
}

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
    vec2 uv = qt_TexCoord0, p = (uv - 0.5) * vec2(res.x / res.y, 1.0) * 1.7;
    float t = time * 0.035;
    vec2 q = vec2(fbm(p + t), fbm(p + vec2(5.2, 1.3) - t));
    vec2 r = vec2(fbm(p + 3.0 * q + vec2(1.7, 9.2) + t * 1.3), fbm(p + 3.0 * q + vec2(8.3, 2.8)));
    float f = fbm(p + 3.2 * r);
    float fold = pow(1.0 - abs(2.0 * fract(f * 2.6) - 1.0), 5.0);
    float v = smoothstep(0.25, 0.95, f) * 0.46 + fold * 0.34 * smoothstep(0.3, 0.8, r.x);
    v *= 1.0 - 0.55 * dot(uv - 0.5, uv - 0.5) * 2.0;
    fragColor = vec4(vec3(v * 0.98, v * 0.99, v * 1.02) + 0.022 + grain(uv), 1.0) * qt_Opacity;
}

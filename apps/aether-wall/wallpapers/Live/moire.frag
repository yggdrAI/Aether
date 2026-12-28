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
    vec2 uv = qt_TexCoord0, p = (uv - 0.5) * vec2(res.x / res.y, 1.0);
    float t = time * 0.06;
    vec2 a = p - vec2(sin(t) * 0.34, cos(t * 0.8) * 0.16), b = p + vec2(sin(t * 0.7) * 0.30, cos(t * 1.1) * 0.20);
    float ka = length(a) * 58.0, kb = length(b) * 58.0;
    float la = smoothstep(-1.0, 1.0, sin(ka) / max(fwidth(ka), 0.12) * 0.55), lb = smoothstep(-1.0, 1.0, sin(kb) / max(fwidth(kb), 0.12) * 0.55);
    float x = abs(la - lb), fall = exp(-dot(p, p) * 1.7);
    fragColor = vec4(vec3(x * (0.06 + 0.40 * fall)) + 0.02 + grain(uv), 1.0) * qt_Opacity;
}

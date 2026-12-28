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
    vec2 uv = qt_TexCoord0, p = (uv - 0.5) * vec2(res.x / res.y, 1.0) * 2.1;
    float h = noise(p + time * 0.03) * 0.62 + noise(p * 2.1 - time * 0.021) * 0.28 + noise(p * 4.3) * 0.06;
    float k = h * 24.0, w = fwidth(k);
    float line = 1.0 - smoothstep(0.0, 1.5 * w, abs(fract(k - 0.5) - 0.5));
    float major = 1.0 - smoothstep(0.0, 2.2 * w, abs(fract(k / 5.0 - 0.5) - 0.5) * 5.0);
    float v = line * mix(0.09, 0.30, smoothstep(0.3, 0.75, h)) + major * 0.36 * smoothstep(0.2, 0.7, h) + h * h * 0.055;
    fragColor = vec4(vec3(v) + 0.026 + grain(uv), 1.0) * qt_Opacity;
}

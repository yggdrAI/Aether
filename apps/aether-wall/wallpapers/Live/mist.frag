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
float ridge(float x, float s) { return noise(vec2(x, s)) * 0.6 + noise(vec2(x * 2.3, s + 7.0)) * 0.26 + noise(vec2(x * 5.7, s + 3.0)) * 0.10 + noise(vec2(x * 14.0, s)) * 0.035; }
void main() {
    vec2 uv = qt_TexCoord0; float a = res.x / res.y;
    vec3 c = vec3(mix(0.10, 0.50, pow(uv.y, 1.25)));
    float d = length((uv - vec2(0.68, 0.27)) * vec2(a, 1.0));
    c += 0.20 * exp(-d * 5.5) + 0.42 * smoothstep(0.078, 0.075, d);
    for (int i = 0; i < 6; i++) {
        float f = float(i) / 5.0, x = uv.x * a * (0.9 + f * 1.1) + time * 0.0035 * (0.4 + f * 2.0) + float(i) * 13.7;
        float top = 0.40 + f * 0.36 - ridge(x * 1.5, float(i) * 4.1) * (0.30 - f * 0.06) + 0.08;
        float in_ = smoothstep(top - 0.0012, top + 0.0012, uv.y);
        float mist = smoothstep(top, top + 0.30, uv.y) * (0.5 + 0.5 * noise(vec2(x * 1.6 - time * 0.02, uv.y * 5.0 + float(i))));
        c = mix(c, vec3(mix(0.36, 0.018, pow(f, 0.62))) + mist * (0.24 * (1.0 - f)), in_);
    }
    fragColor = vec4(c + grain(uv), 1.0) * qt_Opacity;
}

#version 440
// Typing without a password field: every key sends a wave through the wallpaper
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float now;
    float ratio;   // width / height
    float breath;  // the glow while the password is checked
    vec2 origin;   // 0 to 1
    vec4 tint;
    vec4 bad;
    vec4 w0; vec4 w1; vec4 w2; vec4 w3; vec4 w4; vec4 w5; // born, strength, kind: 0 key, 1 deleted, 2 wrong, 3 welcome
};
layout(binding = 1) uniform sampler2D source;
void ring(vec4 w, float d, inout float push, inout float glow, inout float red) {
    float age = now - w.x, life = w.z == 1.0 ? 0.6 : w.z == 3.0 ? 0.5 : 1.6;
    if (age < 0.0 || age >= life) return;
    float t = age / life;
    float front = w.z == 1.0 ? 0.32 * (1.0 - t) : w.z == 3.0 ? 1.5 * t : 1.15 * (1.0 - exp(-1.9 * age));
    float wide = 0.035 + 0.07 * t, x = (d - front) / wide;
    float band = exp(-x * x) * (1.0 - t) * (1.0 - t) * smoothstep(0.0, 0.06, age) * w.y;
    push += sin(x * 2.4) * band;
    if (w.z == 2.0) red += band; else glow += band;
}
void main() {
    vec2 uv = qt_TexCoord0, p = (uv - origin) * vec2(ratio, 1.0);
    float d = length(p), push = 0.0, glow = 0.0, red = 0.0;
    ring(w0, d, push, glow, red); ring(w1, d, push, glow, red); ring(w2, d, push, glow, red);
    ring(w3, d, push, glow, red); ring(w4, d, push, glow, red); ring(w5, d, push, glow, red);
    glow = 1.6 * (1.0 - exp(-glow * 0.75)); // fast typing adds up gently
    vec2 dir = p / max(d, 0.001) / vec2(ratio, 1.0);
    vec3 c = texture(source, clamp(uv - dir * push * 0.022, 0.0, 1.0)).rgb;
    c = mix(c, tint.rgb, clamp(glow * 0.2 + breath * 0.2 * exp(-d * d * 9.0), 0.0, 0.5));
    c = mix(c, bad.rgb, clamp(red * 0.42, 0.0, 0.6));
    fragColor = vec4(c, 1.0) * qt_Opacity;
}

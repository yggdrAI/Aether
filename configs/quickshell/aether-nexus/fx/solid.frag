#version 440
// An icon as a solid object: its own colours, some thickness, a key light, and the glass floor it stands on.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float show;
    float yaw;
    float pitch;
    float glyph;  // 1: a white symbol, gets the material of cool metal
    vec2 size;
    vec4 tint;
};
layout(binding = 1) uniform sampler2D src;
const float HALF = 0.56, FLOOR = -0.66;
mat3 turn(float y, float x) { float cy = cos(y), sy = sin(y), cx = cos(x), sx = sin(x); return mat3(cy, 0.0, sy, 0.0, 1.0, 0.0, -sy, 0.0, cy) * mat3(1.0, 0.0, 0.0, 0.0, cx, -sx, 0.0, sx, cx); }
vec4 body(vec3 o, vec3 d, float blur, bool front) {
    vec3 sum = vec3(0.0); float left = 1.0; const int N = 22; float deep = 0.058;
    for (int i = 0; i < N; i++) {
        float z = -deep + 2.0 * deep * float(i) / float(N - 1), t = (z - o.z) / d.z; if (t < 0.0) continue; vec3 h = o + d * t;
        vec2 uv = vec2(h.x, -h.y) / HALF * 0.5 + 0.5; if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) continue;
        vec4 s = textureLod(src, uv, i == 0 ? blur : blur + 0.5); if (s.a < 0.01) continue; vec3 own = s.rgb / s.a;
        if (glyph > 0.5) own = mix(vec3(0.60, 0.66, 0.73), vec3(0.97, 0.985, 1.0), smoothstep(-0.45, 0.45, h.y + 0.25 * h.x));
        vec3 col;
        if (i == 0) {
            float band = h.x + 0.55 * h.y - yaw * 1.9; col = own * (0.90 + 0.16 * smoothstep(-0.5, 0.5, h.y)) + 0.035;
            col += front ? 0.13 * exp(-band * band * 16.0) + 0.45 * clamp(s.a - textureLod(src, uv - vec2(0.006, 0.012), 0.8).a, 0.0, 1.0) : 0.0;
        } else col = own * mix(0.52, 0.20, float(i) / float(N)) + 0.03;
        sum += left * s.a * col; left *= 1.0 - s.a; if (left < 0.02) break;
    }
    return vec4(sum, 1.0 - left);
}
void main() {
    vec2 p = (qt_TexCoord0 * 2.0 - 1.0) * vec2(size.x / size.y, -1.0);
    vec3 ro = vec3(0.0, 0.34, -4.2), f = normalize(vec3(0.0, -0.10, 0.0) - ro), up = vec3(0.0, f.z, -f.y), rd = normalize(f * 4.9 + vec3(p.x, 0.0, 0.0) + up * p.y);
    mat3 inv = transpose(turn(yaw, pitch)); vec3 c = vec3(0.0, 0.02 + 0.03 * (1.0 - show), 0.0);
    vec4 avg = textureLod(src, vec2(0.5), 7.0); vec3 hue = avg.a > 0.02 ? avg.rgb / avg.a : tint.rgb; if (glyph > 0.5) hue = tint.rgb;
    float top = max(hue.r, max(hue.g, hue.b)); hue = mix(tint.rgb, hue / max(top, 0.2), smoothstep(0.08, 0.35, top) * 0.8);
    vec4 o = body(inv * (ro - c), inv * rd, 0.0, true);
    // Light in the air behind it, and what the floor gives back
    float tz = -ro.z / rd.z; vec2 w = (ro + rd * tz).xy; vec3 air = hue * 0.17 * exp(-dot(w - vec2(0.0, 0.05), w - vec2(0.0, 0.05)) * 2.1);
    float tb = (FLOOR - ro.y) / rd.y;
    if (tb > 0.0 && tb < 9.0) {
        vec3 b = ro + rd * tb; float r = length(b.xz * vec2(1.0, 0.8)), fade = 1.0 - smoothstep(0.25, 1.25, r);
        vec4 m = body(inv * (b - c), inv * vec3(rd.x, -rd.y, rd.z), 2.2, false); vec3 floor_ = hue * 0.11 * exp(-r * r * 3.2) + m.rgb * 0.20 * fade; air += floor_ * (1.0 - o.a);
    }
    vec2 e = min(qt_TexCoord0, 1.0 - qt_TexCoord0); float edge = smoothstep(0.0, 0.16, min(e.x, e.y)); air *= edge; float d = fract(sin(dot(gl_FragCoord.xy, vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
    air = max(air + d / 255.0 * edge, 0.0); vec3 col = o.rgb + air * (1.0 - o.a); float al = max(o.a, max(col.r, max(col.g, col.b)) * 0.8);
    fragColor = vec4(min(col, vec3(1.0)), clamp(al, 0.0, 1.0)) * show * qt_Opacity;
}

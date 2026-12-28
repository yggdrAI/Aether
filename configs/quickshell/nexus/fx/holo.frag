#version 440
// The projector. A ray per pixel into a small 3D scene: the selected thing as an extruded solid (or a
// sphere of points), an orbit around it, and the plate below that it is projected from.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;
    float show;    // 0..1: builds up from below
    float yaw;
    float pitch;
    float energy;  // 1 while working
    float core;    // 1: sphere instead of the thing
    float tone;    // 1: own colours
    float bare;    // 1: only the thing itself
    vec2 size;
    vec4 tint;
};
layout(binding = 1) uniform sampler2D src;
float hash(float n) { return fract(sin(n * 127.1) * 43758.5453); }
float line(float d, float w, float px) { return 1.0 - smoothstep(w, w + px * 1.5, abs(d)); }
const float PI = 3.14159265;
const float BASE = -0.80;
void main() {
    vec2 p = (qt_TexCoord0 * 2.0 - 1.0) * vec2(size.x / size.y, -1.0); if (bare > 0.5) p = p * 0.82 + vec2(0.0, 0.24);
    vec3 ro = vec3(0.0, 0.62, -3.6), f = normalize(vec3(0.0, -0.10, 0.0) - ro), up = vec3(0.0, f.z, -f.y);
    vec3 rd = normalize(f * 3.3 + vec3(p.x, 0.0, 0.0) + up * p.y), c = vec3(0.0, 0.10, 0.0), glow = vec3(0.0);
    vec3 ice = tint.rgb; float px = 2.6 / size.y, bright = 0.0, cover = 0.0; vec3 solid = vec3(0.0);

    // The thing: slices from front to back, the first one its face
    float cy = cos(yaw), sy = sin(yaw), cx = cos(pitch), sx = sin(pitch), zAt = 100.0;
    mat3 rot = mat3(cy, 0.0, sy, 0.0, 1.0, 0.0, -sy, 0.0, cy) * mat3(1.0, 0.0, 0.0, 0.0, cx, -sx, 0.0, sx, cx);
    vec3 lo = transpose(rot) * (ro - c), ld = transpose(rot) * rd; float half_ = 0.50, trans = 1.0;
    if (core < 0.99) {
        const int N = 20; float deep = 0.075, cut = mix(-0.72, 0.80, show), miss = 1.0 - show;
        for (int i = 0; i < N; i++) {
            float z = -deep + 2.0 * deep * float(i) / float(N - 1), t = (z - lo.z) / ld.z; vec3 h = lo + ld * t;
            float row = floor(h.y * 26.0); h.x += (hash(row + floor(time * 24.0)) - 0.5) * 0.5 * miss * miss;
            vec2 uv = vec2(h.x, -h.y) / half_ * 0.5 + 0.5; if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0 || h.y > cut) continue;
            vec4 s = textureLod(src, uv, 0.6); if (s.a < 0.01) continue; vec3 col;
            if (i == 0) {
                vec3 own = s.rgb / s.a; float l = dot(own, vec3(0.30, 0.59, 0.11)); l = 0.20 + 0.92 * l;
                float rim = clamp(s.a - textureLod(src, uv - vec2(0.014, 0.018), 0.6).a, 0.0, 1.0);
                col = mix(l * mix(ice, vec3(1.0), 0.25 + 0.5 * l), own, tone) + rim * 0.55;
                col *= 0.955 + 0.045 * sin((h.y * 190.0 - time * 3.0)) * (1.0 - tone * 0.6); col *= 0.86 + 0.22 * smoothstep(-0.5, 0.5, h.y + h.x * 0.4 * sign(yaw));
            } else col = ice * mix(0.50, 0.10, float(i) / float(N)) * (0.8 + 0.4 * smoothstep(-0.4, 0.5, h.y));
            solid += trans * s.a * col; trans *= 1.0 - s.a; if (zAt > 99.0) zAt = t; if (trans < 0.02) break;
        }
        float t = -lo.z / ld.z; vec3 h = lo + ld * t; if (miss > 0.002) glow += ice * exp(-abs(h.y - cut) * 60.0) * (1.0 - smoothstep(0.42, 0.62, abs(h.x))) * min(1.0, miss * 3.0) * 0.9;
        cover = (1.0 - trans) * (1.0 - core); solid *= 1.0 - core;
    }

    // The sphere of points: both sides of it
    if (core > 0.01) {
        float R = 0.52, b = dot(ro - c, rd), q = dot(ro - c, ro - c) - b * b, d = R * R - q; vec3 sum = vec3(0.0);
        if (d > 0.0) for (int k = 0; k < 2; k++) {
            vec3 n = (ro - c + rd * (-b + (k == 0 ? -sqrt(d) : sqrt(d)))) / R; float lon = atan(n.z, n.x) + time * (0.35 + energy * 0.9) + yaw, lat = asin(clamp(n.y, -1.0, 1.0));
            float bands = 21.0, la = (lat / PI + 0.5) * bands, rw = floor(la), lc = ((rw + 0.5) / bands - 0.5) * PI, cnt = max(5.0, floor(44.0 * cos(lc))), lp = lon / (2.0 * PI) * cnt + rw * 0.5;
            vec2 cell = vec2((fract(lp) - 0.5) * cos(lc) * 2.0 * PI / cnt, (fract(la) - 0.5) * PI / bands); float wave = pow(0.5 + 0.5 * sin(n.y * 5.0 + sin(lon * 2.0) * 1.3 - time * (1.2 + energy * 4.0)), 2.0);
            float r = 0.016 + 0.018 * wave; sum += mix(ice, vec3(1.0), wave * 0.6) * (1.0 - smoothstep(r * 0.55, r + px, length(cell))) * (0.25 + 0.85 * wave) * (k == 0 ? 1.0 : 0.28);
        }
        sum += ice * exp(-q * 9.0) * (0.10 + 0.16 * energy) + ice * exp(-abs(sqrt(max(q, 0.0)) - R) * 34.0) * 0.16; glow += sum * core * smoothstep(0.0, 0.8, show);
    }

    if (bare < 0.5) {
    // Orbit: passes behind and in front
    vec3 nrm = normalize(vec3(0.34 * sin(time * 0.21), 1.0, -0.42 + 0.10 * cos(time * 0.17))), u = normalize(cross(nrm, vec3(0.0, 0.0, 1.0))), v = cross(nrm, u);
    float to = dot(c - ro, nrm) / dot(rd, nrm); vec3 oh = ro + rd * to - c; float oR = 0.88, od = length(oh) - oR, sat = time * (0.55 + energy * 1.6), oa = atan(dot(oh, v), dot(oh, u));
    float tail = pow(1.0 - fract((sat - oa) / (2.0 * PI)), 3.0), hide = to > zAt ? trans : 1.0, opx = max(fwidth(od), 0.001);
    glow += ice * line(od, 0.0015, opx) * (0.13 + 0.85 * tail) * hide;
    vec3 sp = c + (u * cos(sat) + v * sin(sat)) * oR - ro; float sd = length(cross(rd, sp)), st = dot(sp, rd); glow += vec3(1.0) * min(1.0, 0.00016 / (sd * sd + 0.00004)) * (st > zAt ? trans : 1.0) * 0.8;

    // The plate
    float tb = (BASE - ro.y) / rd.y; vec3 bh = ro + rd * tb; float r = length(bh.xz), a = atan(bh.z, bh.x) / (2.0 * PI), rpx = max(fwidth(r), 0.001);
    if (tb > 0.0 && r < 1.4) {
        float g = line(r - 0.42, 0.003, rpx) * 0.85 + line(r - 0.56, 0.0015, rpx) * step(0.30, fract(a * 9.0 + time * 0.06)) * 0.55;
        g += line(r - 0.72, 0.016, rpx) * step(0.80, fract(a * 72.0)) * 0.32 + line(r - 0.90, 0.0015, rpx) * smoothstep(0.35, 1.0, fract(a * 2.0 - time * 0.07)) * 0.75 + line(r - 1.10, 0.001, rpx) * 0.10;
        g += exp(-r * r * 9.0) * (0.34 + 0.05 * sin(time * 2.3)) + exp(-abs(r - 0.42) * 16.0) * 0.10; glow += ice * g * trans * (1.0 - smoothstep(1.12, 1.35, r));
        if (core < 0.99) { vec3 rr = vec3(rd.x, -rd.y, rd.z), l2 = transpose(rot) * (bh - c), d2 = transpose(rot) * rr; float t2 = -l2.z / d2.z; vec3 m = l2 + d2 * t2; vec2 uv = vec2(m.x, -m.y) / half_ * 0.5 + 0.5; if (t2 > 0.0 && uv.x > 0.0 && uv.x < 1.0 && uv.y > 0.0 && uv.y < 1.0) glow += ice * textureLod(src, uv, 3.0).a * 0.14 * show * uv.y * trans; }
    }
    // Light rising from it, with dust
    float tz = -ro.z / rd.z; vec2 w = (ro + rd * tz).xy; float yy = w.y - BASE;
    if (yy > 0.0) { float wide = 0.40 + 0.30 * yy; glow += ice * (1.0 - smoothstep(wide * 0.55, wide, abs(w.x))) * exp(-yy * 2.0) * 0.17 * (0.85 + 0.15 * sin(w.x * 70.0 + time * 0.8)) * trans; }
    for (int i = 0; i < 12; i++) { float s = float(i) + 1.0, y = fract(hash(s) + time * (0.035 + 0.05 * hash(s + 9.0))); vec2 q = vec2((hash(s + 3.0) - 0.5) * (0.7 + 0.7 * y) + 0.03 * sin(time + s), BASE + y * 1.55) - w; glow += ice * min(0.8, 0.00005 / (dot(q, q) + 0.00002)) * sin(y * PI) * (hash(s + 5.0) > 0.5 ? trans : 1.0); }
    }

    vec2 e = min(qt_TexCoord0, 1.0 - qt_TexCoord0); float edge = smoothstep(0.0, 0.07, min(e.x, e.y)); vec3 col = (solid + glow) * edge;
    float al = clamp(max(cover * 0.96 * edge, max(col.r, max(col.g, col.b)) * 0.9), 0.0, 1.0); fragColor = vec4(min(col, vec3(1.0)), al) * qt_Opacity;
}

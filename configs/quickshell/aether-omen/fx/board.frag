#version 440
// The laptop's board, ray marched: black glass, real light, and the readings as light and height.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;
    float holo;      // 0 glass, 1 light
    float fine;      // 1: reflections on the board
    vec4 cam;        // yaw, pitch, distance, focal length
    vec4 look;       // where it looks, aspect
    vec4 loadA; vec4 loadB; vec4 heatA; vec4 heatB;   // cores 0-1; heat 1 is the limit
    vec4 gpu;        // load, heat, memory, awake
    vec4 rest;       // radeon, memory, storage, battery
    vec4 fan;        // angles, speeds 0-1
    vec4 fx;         // traffic, scan position (below -9: none), selected part, lift
    vec4 tint;
    vec4 soft;       // how far the picture fades at left, right, top, bottom
};
#define PI 3.14159265
float box(vec3 p, vec3 b, float r) { vec3 q = abs(p) - b + r; return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0) - r; }
float cyl(vec3 p, float r, float h) { vec2 d = abs(vec2(length(p.xz), p.y)) - vec2(r, h); return min(max(d.x, d.y), 0.0) + length(max(d, 0.0)) - 0.006; }
float load_(int i) { return i < 4 ? loadA[i] : loadB[i - 4]; }
float heat_(int i) { return i < 4 ? heatA[i] : heatB[i - 4]; }
float gLoad, gHeat, gPart, gEdge; // about the nearest thing
float rim(vec2 q, vec2 b) { vec2 d = b - abs(q); return min(d.x, d.y); }
void put(inout vec2 m, float d, float id) { if (d < m.x) m = vec2(d, id); }
vec2 map(vec3 p) {
    float L = fx.w; vec2 m = vec2(box(p - vec3(0, -0.05, 0), vec3(2.12, 0.045, 1.18), 0.04), 1.0);
    // Processor: eight cores on their carrier, the Radeon beside them
    vec3 q = p - vec3(-0.78, L * 0.35, -0.3); float b = box(q - vec3(0, 0.15, 0), vec3(0.52, 0.24, 0.46), 0.0);
    if (b < 0.12) {
        put(m, box(q - vec3(0, 0.02, 0), vec3(0.5, 0.022, 0.44), 0.02), 2.0);
        vec2 g = vec2(0.215, 0.27); vec2 c = clamp(floor(vec2(q.x / g.x, (q.z + 0.11) / g.y) + vec2(2.0, 1.0)), vec2(0), vec2(3, 1)); int i = int(c.x + 4.0 * c.y); float l = load_(i), h = 0.02 + 0.055 * l;
        vec3 r = q - vec3((c.x - 1.5) * g.x, 0.05 + L * 0.18 + h, (c.y - 0.5) * g.y - 0.11); float d = box(r, vec3(0.092, h, 0.118), 0.008); if (d < m.x) { m = vec2(d, 3.0); gLoad = l; gHeat = heat_(i); gEdge = rim(r.xz, vec2(0.092, 0.118)); }
        vec2 cb = 0.5 * g - abs(r.xz), gq = abs(q.xz + vec2(0.0, 0.11)) - vec2(0.43, 0.27); if (max(gq.x, gq.y) < 0.0 && min(cb.x, cb.y) < 0.03) put(m, max(min(cb.x, cb.y), 0.0) + 0.016, 0.0);
        float a = 0.016 + 0.03 * rest.x; vec3 e = q - vec3(0, 0.05 + L * 0.18 + a, 0.31); d = box(e, vec3(0.415, a, 0.062), 0.008); if (d < m.x) { m = vec2(d, 3.0); gLoad = rest.x; gHeat = 0.3; gEdge = rim(e.xz, vec2(0.415, 0.062)); }
    } else put(m, b, 0.0);
    // RTX: the die and eight memory chips
    q = p - vec3(0.72, L * 0.35, -0.3); b = box(q - vec3(0, 0.12, 0), vec3(0.56, 0.2, 0.5), 0.0);
    if (b < 0.12) {
        put(m, box(q - vec3(0, 0.02, 0), vec3(0.54, 0.022, 0.48), 0.02), 2.0);
        float h = 0.026 + 0.045 * gpu.x; float d = box(q - vec3(0, 0.05 + L * 0.18 + h, 0), vec3(0.235, h, 0.235), 0.009); if (d < m.x) { m = vec2(d, 5.0); gLoad = gpu.x; gHeat = gpu.y; gEdge = rim(q.xz, vec2(0.235)); }
        vec3 r = q; float side = r.x > 0.0 ? 1.0 : 0.0; r.x = abs(r.x) - 0.4; float k = clamp(floor(r.z / 0.225 + 2.0), 0.0, 3.0); r.z -= (k - 1.5) * 0.225; d = box(r - vec3(0, 0.06 + L * 0.1, 0), vec3(0.072, 0.018, 0.09), 0.006);
        if (d < m.x) { m = vec2(d, 6.0); gLoad = clamp(gpu.z * 8.0 - (side * 4.0 + k), 0.0, 1.0); gHeat = 0.2; gEdge = rim(r.xz, vec2(0.072, 0.09)); }
    } else put(m, b, 0.0);
    // Memory: two modules with eight chips each
    q = p - vec3(-0.1, L * 0.2, 0.55); b = box(q - vec3(0, 0.04, 0), vec3(0.62, 0.1, 0.26), 0.0);
    if (b < 0.1) { float s = q.z > 0.0 ? 1.0 : -1.0; q.z -= s * 0.125; put(m, box(q - vec3(0, 0.03, 0), vec3(0.6, 0.02, 0.09), 0.008), 2.0); float k = clamp(floor(q.x / 0.145 + 4.0), 0.0, 7.0); vec3 r = q; r.x -= (k - 3.5) * 0.145; float d = box(r - vec3(0, 0.062, 0), vec3(0.055, 0.018, 0.06), 0.008); if (d < m.x) { m = vec2(d, 7.0); gLoad = clamp(rest.y * 8.0 - k, 0.0, 1.0); gHeat = 0.2; gEdge = rim(r.xz, vec2(0.055, 0.06)); } } else put(m, b, 0.0);
    // Storage
    q = p - vec3(1.05, L * 0.2, 0.6); b = box(q - vec3(0, 0.04, 0), vec3(0.46, 0.1, 0.17), 0.0);
    if (b < 0.1) { put(m, box(q - vec3(0, 0.03, 0), vec3(0.44, 0.02, 0.14), 0.01), 2.0); float k = clamp(floor(q.x / 0.27 + 1.5), 0.0, 2.0); vec3 r = q; r.x -= (k - 1.0) * 0.27; float d = box(r - vec3(0, 0.066, 0), vec3(0.11, 0.02, 0.1), 0.01); if (d < m.x) { m = vec2(d, 8.0); gLoad = rest.z; gHeat = 0.2; gEdge = rim(r.xz, vec2(0.11, 0.1)); } } else put(m, b, 0.0);
    // Battery
    q = p - vec3(-1.4, L * 0.2, 0.62); b = box(q - vec3(0, 0.04, 0), vec3(0.54, 0.1, 0.36), 0.0);
    if (b < 0.1) { float d = box(q - vec3(0, 0.045, 0), vec3(0.52, 0.04, 0.33), 0.03); if (d < m.x) { m = vec2(d, 9.0); gLoad = rest.w; gHeat = 0.0; gPart = q.x / 0.52 * 0.5 + 0.5; gEdge = rim(q.xz, vec2(0.52, 0.33)); } } else put(m, b, 0.0);
    // Two fans
    float s = p.x > 0.0 ? 1.0 : -1.0; q = p - vec3(s * 1.69, L * 0.35, -0.42); b = box(q - vec3(0, 0.05, 0), vec3(0.4, 0.13, 0.4), 0.0);
    if (b < 0.1) {
        float r = length(q.xz); float d = max(box(q - vec3(0, 0.05, 0), vec3(0.37, 0.05, 0.37), 0.05), 0.325 - r); put(m, d, 10.0);
        put(m, cyl(q - vec3(0, 0.055, 0), 0.085, 0.045), 12.0);
        float a = atan(q.z, q.x) + (s < 0.0 ? fan.x : fan.y) + r * 2.6, n = 2.0 * PI / 13.0; a = mod(a + n * 0.5, n) - n * 0.5; vec3 t = vec3(r - 0.195, q.y - 0.05, a * r); t.yz = mat2(0.8, 0.6, -0.6, 0.8) * t.yz; d = box(t, vec3(0.105, 0.036, 0.006), 0.005) * 0.7; put(m, d, 11.0);
    } else put(m, b, 0.0);
    return m;
}
vec3 normal(vec3 p, float e) { vec2 k = vec2(1, -1); return normalize(k.xyy * map(p + k.xyy * e).x + k.yyx * map(p + k.yyx * e).x + k.yxy * map(p + k.yxy * e).x + k.xxx * map(p + k.xxx * e).x); }
// A dark studio: one long soft light above, a cool rim behind, a faint one from the front
vec3 studio(vec3 d) {
    float a = smoothstep(0.32, 0.0, abs(d.x + 0.25 - d.z * 0.35)) * smoothstep(0.25, 0.85, d.y);
    float b = smoothstep(0.18, 0.0, abs(d.y - 0.2)) * smoothstep(0.2, 0.95, -d.z);
    float c = smoothstep(0.5, 0.0, length(d - normalize(vec3(0.75, 0.5, 0.45))));
    return vec3(0.95, 0.97, 1.0) * a * 0.8 + vec3(0.72, 0.84, 1.0) * b * 0.5 + vec3(0.9, 0.95, 1.0) * c * 0.10 + vec3(0.012, 0.014, 0.018) * (1.0 + d.y);
}
vec3 warm(float h) { vec3 c = mix(tint.rgb, vec3(1.0, 0.60, 0.26), smoothstep(0.72, 0.9, h)); return mix(c, vec3(1.0, 0.23, 0.13), smoothstep(0.92, 1.0, h)); }
float line(float x, float w, float aa) { return smoothstep(w + aa, w, abs(x)); }
float in_(vec3 p, vec2 c, vec2 h) { vec2 d = abs(p.xz - c) - h; return max(d.x, d.y) < 0.0 && p.y > 0.0 ? 1.0 : 0.0; }
float part_(vec3 p) { return in_(p, vec2(-0.78, -0.3), vec2(0.51, 0.45)) + 2.0 * in_(p, vec2(0.72, -0.3), vec2(0.55, 0.49)) + 3.0 * in_(p, vec2(-0.1, 0.55), vec2(0.61, 0.24)) + 4.0 * in_(p, vec2(1.05, 0.6), vec2(0.45, 0.15)) + 5.0 * in_(p, vec2(-1.4, 0.62), vec2(0.53, 0.34)) + 6.0 * in_(p, vec2(-1.69, -0.42), vec2(0.38)) + 7.0 * in_(p, vec2(1.69, -0.42), vec2(0.38)); }
// Conductors in the board, with light running along them as data does
vec3 traces(vec3 p, float t) {
    float aa = 0.0016 * t, s = 0.0; vec3 c = vec3(0); float run = time * 0.35;
    float z = p.z + 0.3, k = z / 0.052; float id = floor(k + 0.5);
    if (p.x > -0.28 && p.x < 0.18 && abs(id) < 6.5) { float l = line(z - id * 0.052, 0.0028, aa); float f = fract(p.x * 0.9 + run * (mod(id, 2.0) * 2.0 - 1.0) + id * 0.37); s += l; c += l * smoothstep(0.86, 1.0, f) * gpu.x * 4.0; }
    float x = p.x + 0.72; k = x / 0.06; id = floor(k + 0.5);
    if (p.z > 0.14 && p.z < 0.42 && abs(id - 4.5) < 5.0) { float xx = p.x + 0.72 - id * 0.06; float l = line(xx, 0.0028, aa); s += l; c += l * smoothstep(0.85, 1.0, fract(p.z * 1.2 - run + id * 0.29)) * (0.2 + fx.x) * 2.0; }
    float d = p.x - p.z; k = d / 0.05; id = floor(k + 0.5);
    if (p.z > 0.16 && p.z < 0.5 && id > 8.5 && id < 14.5) { float l = line(d - id * 0.05, 0.004, aa); s += l; c += l * smoothstep(0.85, 1.0, fract(p.z * 1.4 - run + id * 0.21)) * rest.z * 4.0; }
    float edge = min(2.12 - abs(p.x), 1.18 - abs(p.z)); s += line(edge - 0.05, 0.0022, aa) * 0.8;
    return (vec3(0.11) * s + c) * tint.rgb;
}
vec3 shade(vec3 p, vec3 rd, float id, float t, float load, float heat, float part, bool deep) {
    float eg = gEdge; vec3 n = normal(p, 0.0012 + 0.0004 * t), r = reflect(rd, n); float f = pow(1.0 - max(dot(n, -rd), 0.0), 5.0), nv = max(dot(n, -rd), 0.0); vec3 env = studio(r);
    float ao = clamp(0.35 + 0.65 * map(p + n * 0.07).x / 0.07, 0.0, 1.0); vec3 key = normalize(vec3(-0.35, 0.9, 0.25)); float dif = max(dot(n, key), 0.0);
    vec3 c;
    if (id < 1.5) { c = vec3(0.007, 0.008, 0.010) * (0.4 + dif) + env * (0.065 + 0.9 * f); if (n.y > 0.9) c += traces(p, t) * ao; }
    else if (id < 2.5) c = vec3(0.010, 0.011, 0.013) * (0.4 + dif) + env * (0.12 + 0.8 * f);
    else if (id < 8.5) { // smoked glass; light runs in its edge and rises from below with the load
        vec3 g = warm(heat); float on = id > 4.5 && id < 6.5 ? gpu.w : 1.0, die = id < 5.5 ? 1.0 : 0.0, w = 0.0035 + 0.0012 * t, up = clamp(n.y, 0.0, 1.0);
        float edge = smoothstep(w + 0.006, 0.004, eg) * up, deepl = exp(-max(eg, 0.0) * 16.0);
        float e = edge * (0.10 + 1.5 * load) + deepl * load * 0.24 * up + die * load * load * 0.09 * up + (1.0 - up) * load * 0.16;
        c = vec3(0.007, 0.0078, 0.0095) * (0.3 + dif) + env * (0.11 + 0.89 * f) + g * e * on * mix(0.45, 1.0, die); }
    else if (id < 9.5) { vec3 g = load < 0.15 ? vec3(1.0, 0.45, 0.2) : tint.rgb; float x = fract(part * 4.0), cell = smoothstep(0.02, 0.035, min(x, 1.0 - x)), on = smoothstep(part - 0.004, part + 0.004, load), up = clamp(n.y, 0.0, 1.0);
        c = vec3(0.008, 0.009, 0.011) * (0.4 + dif) + env * (0.10 + 0.85 * f) + g * on * up * (0.05 * cell + 0.5 * exp(-abs(part - load) * 130.0) + 0.35 * smoothstep(0.012, 0.004, eg)); }
    else if (id < 10.5) c = vec3(0.016, 0.018, 0.021) * (0.4 + dif) + env * (0.16 + 0.8 * f);
    else c = vec3(0.045, 0.05, 0.058) * (0.3 + dif) + env * (0.34 + 0.6 * f);
    return c * (deep ? ao : mix(ao, 1.0, 0.4));
}
float march(vec3 ro, vec3 rd, float t, float far, int steps, out vec2 hit, out vec3 glow, out float near, bool light) {
    glow = vec3(0); near = 1.0; hit = vec2(0);
    for (int i = 0; i < steps; i++) { vec3 p = ro + rd * t; hit = map(p); float d = hit.x; if (light && (hit.y == 3.0 || hit.y == 5.0)) glow += warm(gHeat) * gLoad * gLoad * (hit.y == 5.0 ? gpu.w : 1.0) * exp(-max(d, 0.0) * 16.0) * 0.022; near = min(near, d / t); if (d < 0.0006 * t) return t; t += d * 0.86; if (t > far) return -1.0; }
    return hit.x < 0.006 * t ? t : -1.0; // steps used up along an edge: that is the edge
}
// Everything as light: walk through all of it and gather where surfaces are
vec3 light(vec3 ro, vec3 rd, float t, float far) {
    vec3 c = vec3(0); float sel = fx.z;
    for (int i = 0; i < 74; i++) { vec3 p = ro + rd * t; vec2 h = map(p); float d = abs(h.x); if (h.y > 0.0) { float hot = h.y == 3.0 || h.y == 5.0 ? 1.0 : 0.0; vec3 g = hot > 0.0 ? warm(gHeat) : tint.rgb; float l = h.y < 1.5 ? 0.10 : h.y < 2.5 ? 0.32 : 0.55 + 1.2 * hot * gLoad; if (fx.z > 0.5) { float me = part_(p); l *= abs(me - fx.z) < 0.5 || fx.z > 5.5 && me > 5.5 ? 1.5 : 0.45; } float layer = 0.72 + 0.28 * sin(p.y * 210.0 - time * 1.5); c += g * l * layer * exp(-d * 150.0) * 0.085; c += g * hot * gLoad * exp(-d * 14.0) * 0.008; } t += max(d * 0.8, 0.0085); if (t > far) break; }
    return c;
}
void main() {
    vec2 uv = (qt_TexCoord0 - 0.5) * vec2(2.0 * look.w, -2.0);
    float cp = cos(cam.y); vec3 dir = vec3(cp * sin(cam.x), sin(cam.y), cp * cos(cam.x)), ro = look.xyz + dir * cam.z, f = -dir, r = normalize(cross(f, vec3(0, 1, 0))), u = cross(r, f), rd = normalize(f * cam.w + r * uv.x + u * uv.y);
    vec3 c = vec3(0); float a = 0.0;
    // Only where the board can be
    vec3 lo = vec3(-2.2, -0.12, -1.26), hi = vec3(2.2, 0.55 + fx.w * 0.6, 1.26), i1 = (lo - ro) / rd, i2 = (hi - ro) / rd, mn = min(i1, i2), mx = max(i1, i2); float t0 = max(max(mn.x, mn.y), max(mn.z, 0.01)), t1 = min(mx.x, min(mx.y, mx.z));
    if (t1 > t0) {
        if (holo < 0.99) {
            vec2 h; vec3 gl; float near; float t = march(ro, rd, t0, t1, 96, h, gl, near, true);
            if (t > 0.0) {
                vec3 p = ro + rd * t; map(p); float ld = gLoad, ht = gHeat, pt = gPart; c = shade(p, rd, h.y, t, ld, ht, pt, true); a = 1.0;
                if (fine > 0.5 && (h.y < 2.5)) { vec3 n = normal(p, 0.002); if (n.y > 0.9) { vec3 rr = reflect(rd, n), g2; vec2 h2; float n2; float t2 = march(p + n * 0.01, rr, 0.02, 1.1, 34, h2, g2, n2, true); float k = 0.16 + 0.8 * pow(1.0 - max(dot(n, -rd), 0.0), 4.0); if (t2 > 0.0) { vec3 q = p + n * 0.01 + rr * t2; map(q); c += (shade(q, rr, h2.y, t + t2, gLoad, gHeat, gPart, false) - studio(rr)) * k * (1.0 - t2 / 1.1); } c += g2 * k * 1.6; } }
                if (fx.z > 0.5) { float me = part_(p); bool on = abs(me - fx.z) < 0.5 || fx.z > 5.5 && me > 5.5; c = on ? c * 1.25 + tint.rgb * 0.006 : c * 0.5; }
            } else a = smoothstep(0.0022, 0.0, near) * 0.3;
            c += gl;
        }
        if (holo > 0.01) { vec3 l = light(ro, rd, t0, t1); float m = max(l.r, max(l.g, l.b)); c = mix(c, l * mix(vec3(1), tint.rgb, 0.6) * (0.35 + 4.2 * m), holo); a *= 1.0 - holo; }
        // The reading beam: a thin sheet of light that crosses the board
        if (fx.y > -9.0) { float tp = (fx.y - ro.x) / rd.x; if (tp > t0 && tp < t1) { vec3 p = ro + rd * tp; float s = smoothstep(0.42, 0.0, p.y) * smoothstep(1.22, 1.1, abs(p.z)); c += tint.rgb * s * 0.05; } vec3 p = ro + rd * ((0.0 - ro.y) / rd.y); float s = exp(-abs(p.x - fx.y) * 42.0) * step(abs(p.z), 1.18); c += tint.rgb * s * 0.4; }
    }
    c = c / (1.0 + c * 0.28); c = pow(max(c, 0.0), vec3(0.4545)); c *= mix(1.0, 0.94, dot(uv, uv) * 0.1);
    float dn = fract(sin(dot(qt_TexCoord0, vec2(12.9898, 78.233))) * 43758.5453); c += (dn - 0.5) / 200.0 * a;
    a = max(a, min(1.0, max(c.r, max(c.g, c.b))));
    vec2 t = qt_TexCoord0; float s = smoothstep(0.0, max(soft.x, 0.0001), t.x) * smoothstep(0.0, max(soft.y, 0.0001), 1.0 - t.x) * smoothstep(0.0, max(soft.z, 0.0001), t.y) * smoothstep(0.0, max(soft.w, 0.0001), 1.0 - t.y);
    fragColor = vec4(c, a) * qt_Opacity * s;
}

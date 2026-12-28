#version 440
// Glass on the lock screen: the blurred wallpaper behind this item, tinted, with a fine edge
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float corner;
    vec2 area;
    vec4 region; // x, y, width, height of this item on the screen, 0 to 1
    vec4 fill;
    vec4 rim;
    vec4 edge;
    float shine;
};
layout(binding = 1) uniform sampler2D src;
float box(vec2 p, vec2 h, float r) { vec2 q = abs(p) - h + r; return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r; }
void main() {
    vec2 uv = qt_TexCoord0, p = (uv - 0.5) * area;
    float d = box(p, area * 0.5, corner), shape = 1.0 - smoothstep(-1.0, 0.0, d);
    vec3 c = texture(src, region.xy + uv * region.zw).rgb;
    c = mix(c, fill.rgb / max(fill.a, 0.001), fill.a);
    c += shine * (1.0 - smoothstep(0.0, 0.7, uv.y));
    vec4 line = mix(rim, edge, smoothstep(0.0, 0.6, uv.y));
    float on = smoothstep(-2.0, -1.0, d) * shape;
    c = c * (1.0 - line.a * on) + line.rgb * on;
    fragColor = vec4(c, 1.0) * shape * qt_Opacity;
}

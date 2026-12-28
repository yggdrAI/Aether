#version 440
// The still picture is dimmed around the choice. One shape draws the dimming, the opening, its line and a faint light,
// so they move as one and stay sharp at any place between two pixels.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float dim;      // how dark the rest becomes
    float corner;
    float glow;
    vec2 size;
    vec2 pad0;
    vec4 hole;      // x, y, width, height
    vec4 line;      // colour of the line, not multiplied
    vec4 light;     // colour of the light around it
};
float box(vec2 p, vec2 h, float r) { vec2 q = abs(p) - h + r; return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r; }
void main() {
    vec2 p = qt_TexCoord0 * size, h = max(hole.zw * 0.5, vec2(0.0));
    float d = box(p - hole.xy - h, h, min(corner, min(h.x, h.y)));
    float outside = smoothstep(-0.5, 0.5, d);
    vec4 c = vec4(vec3(0.01, 0.015, 0.02), 1.0) * dim * outside;
    float g = exp(-max(d, 0.0) / 9.0) * outside * glow * light.a;
    c = vec4(light.rgb, 1.0) * g + c * (1.0 - g);
    float l = (1.0 - smoothstep(0.25, 1.25, abs(d - 0.75))) * line.a;
    c = vec4(line.rgb, 1.0) * l + c * (1.0 - l);
    fragColor = c * qt_Opacity;
}

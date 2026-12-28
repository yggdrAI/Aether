#version 440
// Soft shadow around a piece of glass, left out beneath it: glass is see-through, and a shadow
// under it would only make it grey.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float strength;
    float soft;
    float corner;
    float drop;
    vec2 area;  // this item
    vec2 plate; // the glass, in its middle
};
float box(vec2 p, vec2 half_, float r) { vec2 q = abs(p) - half_ + r; return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r; }
void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * area;
    float d = box(p - vec2(0.0, drop), plate * 0.5 - soft * 0.1, corner + soft * 0.2);
    float a = 1.0 - smoothstep(-soft * 0.75, soft * 0.75, d);
    a *= a * strength * smoothstep(-0.5, 0.5, box(p, plate * 0.5, corner)) * qt_Opacity;
    fragColor = vec4(0.0, 0.0, 0.0, a);
}

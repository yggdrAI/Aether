#version 440
// An icon in silver; "tone" gives it its own colours back
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf { mat4 qt_Matrix; float qt_Opacity; float tone; float lift; };
layout(binding = 1) uniform sampler2D src;
void main() {
    vec4 s = texture(src, qt_TexCoord0); vec3 c = s.a > 0.0 ? s.rgb / s.a : vec3(0.0); float l = dot(c, vec3(0.30, 0.59, 0.11));
    l = (0.26 + 0.70 * smoothstep(0.0, 0.95, l)) * lift; fragColor = vec4(mix(l * vec3(0.95, 0.975, 1.0), c, tone), 1.0) * s.a * qt_Opacity;
}

#version 440
// Lets a list run out softly instead of cutting it off at a line
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf { mat4 qt_Matrix; float qt_Opacity; float from; float to; float along; float side; };
layout(binding = 1) uniform sampler2D source;
void main() { float x = mix(qt_TexCoord0.y, qt_TexCoord0.x, side) * along; fragColor = texture(source, qt_TexCoord0) * (from > 0.5 ? smoothstep(0.0, from, x) : 1.0) * (to > 0.5 ? smoothstep(0.0, to, along - x) : 1.0) * qt_Opacity; }

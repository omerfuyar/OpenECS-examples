#version 450
// A pixel of a triangle: the texture's, times the colour between the corners'. For Vulkan, a fragment shader's texture is in set 2.

layout(location = 0) in vec2 spot;
layout(location = 1) in vec4 tint;
layout(set = 2, binding = 0) uniform sampler2D image;
layout(location = 0) out vec4 color;

void main() { color = texture(image, spot) * tint; }

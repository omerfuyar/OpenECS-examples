// A sample of GLSL for the viewer: a fragment shader that tints a texture
#version 450

layout(set = 2, binding = 0) uniform sampler2D image;
layout(set = 3, binding = 0) uniform Tint
{
    vec4 tint;
};

layout(location = 0) in vec2 uv;
layout(location = 0) out vec4 color;

void main()
{
    color = texture(image, uv) * tint * 1.5;
}

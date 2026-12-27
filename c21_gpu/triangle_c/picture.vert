#version 450
// A corner of a triangle: its place in the surface's pixels, where it reads the texture, and its colour. For Vulkan, a vertex shader's uniform block is in
// set 1 (OpenECS DESIGN 5.5).

layout(location = 0) in vec2 point;
layout(location = 1) in vec2 spot;
layout(location = 2) in vec4 tint;
layout(set = 1, binding = 0) uniform Surface { vec2 size; };
layout(location = 0) out vec2 outSpot;
layout(location = 1) out vec4 outTint;

void main() {
  // the GPU counts from -1 to 1, from the bottom up
  gl_Position = vec4(point.x / size.x * 2.0 - 1.0, 1.0 - point.y / size.y * 2.0, 0.0, 1.0);
  outSpot = spot;
  outTint = tint;
}

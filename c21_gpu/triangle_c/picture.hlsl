// The shaders of picture.vert and picture.frag for Direct3D 12: a vertex's attribute n is TEXCOORDn, and what is a set for Vulkan is a space here.

cbuffer Surface : register(b0, space1) { float2 size; };
Texture2D<float4> image : register(t0, space2);
SamplerState look : register(s0, space2);

struct Corner {
  float4 position : SV_Position;
  float2 spot : TEXCOORD0;
  float4 tint : TEXCOORD1;
};

Corner vertexMain(float2 place : TEXCOORD0, float2 spot : TEXCOORD1, float4 tint : TEXCOORD2) {
  Corner corner;
  corner.position = float4(place.x / size.x * 2.0 - 1.0, 1.0 - place.y / size.y * 2.0, 0.0, 1.0);
  corner.spot = spot;
  corner.tint = tint;
  return corner;
}

float4 fragmentMain(Corner corner) : SV_Target { return image.Sample(look, corner.spot) * corner.tint; }

-- A panel that draws, with the GPU, the shapes that draw has for pixels: a rounded rectangle and its edge, a circle and a ring, an outline, two
-- clips, one inside the other, a pipeline of its own inside a clip, a texture of two pixels drawn larger, sharp and smooth, by its filter, text in a
-- font and in its bold style, and an icon of ui's. shapes_c draws the same picture in C, but for the pipelines. gpu's shapes take draw's arguments,
-- so a plugin that draws with draw draws the same with gpu.

local ecs = require("ecs")
local ffi = require("ffi")
local draw = require("draw")
local gpu = require("gpu")
local ui = require("ui")

local regular = draw.font("ui")
local bold = draw.styledFont("ui", "bold")

-- a pipeline of its own, which draws one triangle over the whole surface in teal; inside a clip, only the clip shows it. nil without a GPU device
local cover = gpu.buffer("vertex", ffi.new("float[6]", -1, -1, 3, -1, -1, 3))
local teal = gpu.pipeline({
  vertex = gpu.shader({ stage = "vertex", glsl = "#version 450\nlayout(location = 0) in vec2 point;\nvoid main() { gl_Position = vec4(point, 0.0, 1.0); }\n" }),
  fragment = gpu.shader({ stage = "fragment", glsl = "#version 450\nlayout(location = 0) out vec4 color;\nvoid main() { color = vec4(0.0, 128.0 / 255.0, 128.0 / 255.0, 1.0); }\n" }),
  attributes = { "float2" },
  depth = false,
})

-- a texture of two pixels, red and blue, ARGB with premultiplied alpha in the native byte order: blue, green, red, then alpha. Drawn larger,
-- the one whose filter is "nearest" keeps two sharp halves, as pixel art wants, and the one that keeps "linear" blends them. nil without a GPU device
local PIXELS = string.char(0x6A, 0x61, 0xBF, 0xFF, 0xAC, 0x81, 0x5E, 0xFF)
local sharp, soft = gpu.texture(2, 1, PIXELS), gpu.texture(2, 1, PIXELS)

if sharp then
  sharp:setFilter("nearest")
end

-- a pipeline that samples a texture across a rectangle, given in pixels as its fragment uniforms; a draw's texture is sampled by its filter too
local sampled = gpu.pipeline({
  vertex = gpu.shader({ stage = "vertex", glsl = "#version 450\nlayout(location = 0) in vec2 point;\nvoid main() { gl_Position = vec4(point, 0.0, 1.0); }\n" }),
  fragment = gpu.shader({ stage = "fragment", glsl = [[
#version 450
layout(set = 2, binding = 0) uniform sampler2D image;
layout(set = 3, binding = 0) uniform Area { vec4 area; };
layout(location = 0) out vec4 color;
void main() { color = texture(image, (gl_FragCoord.xy - area.xy) / area.zw); }
]] }),
  attributes = { "float2" },
  depth = false,
})

-- an icon of ui's, in a square of 32 units; ui says false for a name that no plugin registered, so another is drawn in its place
local function icon(surface, x, y)
  if not ui.drawIcon(surface, "shapes.none", x, y, 32, "#EBCB8B") then
    ui.drawIcon(surface, "stop", x, y, 32, "#EBCB8B")
  end
end

local function picture(surface, draws)
  gpu.clear(surface, "#1B2A4A")
  gpu.rounded(surface, 10, 10, 60, 40, 12, "#BF616A")
  gpu.roundedOutline(surface, 80, 10, 60, 40, 12, 4, "#A3BE8C")
  gpu.circle(surface, 40, 80, 20, 0, "#EBCB8B")
  gpu.circle(surface, 110, 80, 20, 4, "#5E81AC")
  gpu.outline(surface, 150, 10, 40, 40, 3, "#88C0D0")

  -- the inner clip keeps to the outer one: its clear fills only where both overlap
  gpu.clip(surface, 150, 60, 20, 40, function()
    gpu.fill(surface, 150, 60, 40, 40, "#B48EAD")
    gpu.clip(surface, 150, 60, 40, 10, function()
      gpu.clear(surface, "#D08770")
    end)
  end)

  -- pipelines keep to a clip too
  if teal and cover then
    gpu.clip(surface, 200, 10, 30, 40, function()
      gpu.draw(surface, teal, { vertices = cover })
    end)
  end

  if sharp and soft and sampled and cover then
    gpu.image(surface, sharp, 250, 10, 40, 20)
    gpu.image(surface, soft, 250, 40, 40, 20)
    local s = surface.scale
    gpu.clip(surface, 250, 70, 40, 20, function()
      gpu.draw(surface, sampled, { vertices = cover, texture = sharp, fragmentUniforms = ffi.new("float[4]", 250 * s, 70 * s, 40 * s, 20 * s) })
    end)
  end

  icon(surface, 80, 112)

  gpu.text(surface, regular, "Wide", 10, 110, 16, "#ECEFF4")
  gpu.text(surface, bold, "Wide", 10, 130, 16, "#ECEFF4")

  -- a row of numbers that change at each draw: gpu keeps the last texts it laid out, so words that stay are laid out once, and
  -- drops the oldest, so numbers that change do not fill the memory
  for k = 0, 15 do
    gpu.text(surface, regular, tostring(draws * 16 + k), 10 + k * 40, 155, 12, "#81A1C1")
  end
end

ecs.panel.registerType({
  name = "panel",
  title = "Shapes in Lua",
  surface = "gpu",
  create = function(panel) return { panel = panel, draws = 0 } end,
  draw = function(self, surface)
    self.draws = self.draws + 1
    picture(surface, self.draws)
  end,
  -- the panel draws again when the pointer moves over it, so its numbers change
  event = function(self, event)
    if event.type == "pointerMove" then self.panel:redraw() end
  end,
  -- its count of draws, and its textures' filters, which the test reads; a new panel counts from 0
  saveState = function(self) return { draws = self.draws, filters = sharp and { sharp:filter(), soft:filter() } } end,
})

-- the same icon in a panel of pixels, which draw draws: ui draws it on either surface
ecs.panel.registerType({
  name = "icon",
  title = "An icon in pixels",
  create = function() return {} end,
  draw = function(_, surface)
    draw.fill(surface, 0, 0, surface.width / surface.scale, surface.height / surface.scale, "#1B2A4A")
    icon(surface, 8, 8)
  end,
})

ecs.service.register({
  showIcon = {
    sig = "void()",
    doc = "Open the panel of an icon in pixels",
    fn = function() ecs.layout.openOrFocus("shapes.icon") end,
  },
})

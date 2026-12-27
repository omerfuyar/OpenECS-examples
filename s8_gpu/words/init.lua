-- Two panels with the same text: one draws it on the GPU with gpu, the other into pixels with draw. Both take the same arguments, and the glyphs of both come from draw, so the
-- panels look the same.

local ecs = require("ecs")
local draw = require("draw")
local gpu = require("gpu")

local STYLES = { "", "italic", "bold italic", "underline", "italic strike" }

-- a font made for this example, whose two signs have colours of their own, as an emoji's: a red heart with a half clear shine, and a half clear blue diamond
local COLORS = draw.font(ecs.plugin.folder .. "colors.ttf")

---@param by table draw or gpu
---@param surface ecs.Surface
local function picture(by, surface)
  by.fill(surface, 0, 0, surface.width / surface.scale, surface.height / surface.scale, "background")

  for i, style in ipairs(STYLES) do
    by.text(surface, draw.styledFont("ui", style), "Af fine \"quoted\"\tjWy", 8, 30 * i - 22, 20, "text")
  end

  by.text(surface, draw.font("ui"), "Two\nlines", 8, 160, 14, "#A3BE8C99")

  -- the signs keep their colours, and take only how clear the text's colour is
  by.fill(surface, 190, 160, 90, 36, "#FFFFFF")
  by.text(surface, COLORS, "♥◆", 192, 160, 24, "text")
  by.text(surface, COLORS, "♥◆", 236, 160, 24, "#00000080")

  -- rectangles side by side meet, at any scale, as each edge goes to a whole pixel
  for i = 0, 9 do
    by.fill(surface, 100 + 7 * i, 160, 7, 21, "#5E81AC")
  end
end

ecs.panel.registerType({
  name = "gpu",
  title = "Drawn by gpu",
  surface = "gpu",
  draw = function(_, surface) picture(gpu, surface) end,
})

ecs.panel.registerType({
  name = "draw",
  title = "Drawn by draw",
  draw = function(_, surface) picture(draw, surface) end,
})

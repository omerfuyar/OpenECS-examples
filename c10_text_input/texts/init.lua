-- Texts that a field does not hold: one of several lines, one far wider than the panel, one in a colour without alpha, and one half transparent.
-- Space changes the first one's colour. test-texts.lua looks at what draw makes of them.

local ecs = require("ecs")
local draw = require("draw")

local SIZE = 16 -- in layout units
local LINES = { "the widest of its lines", "the last" }

-- each panel's state is an object of Texts, whose functions are methods
local Texts = {}
Texts.__index = Texts

function Texts.create(panel)
  return setmetatable({ panel = panel, color = "#FF0000" }, Texts)
end

function Texts:draw(surface)
  local font = draw.font("ui")
  surface:fill(0, 0, surface.width, surface.height, "#000000")

  -- a new line in a text starts a line below, and the text is as wide as its widest line
  local text = table.concat(LINES, "\n")
  local drawn = draw.text(surface, font, text, 0, 0, SIZE, self.color)
  local measured, lineHeight = font:measure(text, SIZE, surface.scale)
  self.widths = { drawn = drawn, measured = measured, lineHeight = lineHeight }

  for i, line in ipairs(LINES) do
    self.widths[i] = font:measure(line, SIZE, surface.scale)
  end

  -- a text costs no more than what shows of it, however long it is
  draw.text(surface, font, ("far wider than its panel, "):rep(4000), 0, 80, SIZE, "#00FF00")
  draw.text(surface, font, "a colour without alpha", 0, 120, SIZE, "#FFFFFF00")
  draw.text(surface, font, "██", 0, 160, SIZE, "#FFFFFF80")
end

function Texts:event(event)
  if event.type == "keyDown" and event.key == "Space" then
    self.color = self.color == "#FF0000" and "#0000FF" or "#FF0000"
    self.panel:redraw()
  end
end

-- the widths are saved, so the test can read them
function Texts:saveState()
  return self.widths
end

ecs.panel.registerType({
  name = "panel",
  title = "Texts",
  create = Texts.create,
  draw = Texts.draw,
  event = Texts.event,
  saveState = Texts.saveState,
})

-- Two panel types and a setting. The panel list (Alt+W, then .) finds the panel types, and the settings window (Alt+W, then ",") changes the setting.

local ecs = require("ecs")
local draw = require("draw")

local shown = {} -- the title of every open panel, by its handle

-- the settings window lists the setting with its description, and checks what the user types against its type
ecs.setting.declare({
  name = "color",
  type = "color",
  description = "Colour of the shapes",
  default = "#A3BE8C",
  changed = function(color)
    for panel, title in pairs(shown) do
      panel.title = title .. ", " .. color
      panel:redraw()
    end
  end,
})
ecs.setting.declare({ name = "folder", type = "folder", description = "Folder for shapes", default = "/tmp/shapes" })
ecs.setting.declare({ name = "secret", type = "bool", description = "Internal state", default = false, hidden = true })

-- registers a panel type that draws one shape; the panel list shows its title and name, and the menu Panel lists it under its
-- category, or under Other without one
local function shape(localName, title, category, drawShape)
  ecs.panel.registerType({
    name = localName,
    title = title,
    category = category,
    create = function(panel)
      -- the tab shows the colour, so the user sees the setting change
      shown[panel] = title
      panel.title = title .. ", " .. ecs.setting.get("shapes.color")
      return { panel = panel }
    end,
    destroy = function(state)
      shown[state.panel] = nil
    end,
    draw = function(_, surface)
      surface:fill(0, 0, surface.width, surface.height, "#2E3440")
      drawShape(surface, ecs.setting.get("shapes.color"))
    end,
  })
end

-- sizes are in layout units, which draw turns into the surface's pixels
local function middle(surface)
  local width, height = surface.width / surface.scale, surface.height / surface.scale
  local size = math.min(width, height) / 2
  return (width - size) / 2, (height - size) / 2, size
end

shape("square", "Square", "Shapes", function(surface, color)
  local x, y, size = middle(surface)
  draw.fill(surface, x, y, size, size, color)
end)

shape("frame", "Frame", nil, function(surface, color)
  local x, y, size = middle(surface)
  draw.outline(surface, x, y, size, size, 4, color)
end)

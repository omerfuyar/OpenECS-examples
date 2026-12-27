-- Two panel types and their settings. The panel list (Alt+W, then .) finds the panel types, and the settings window (Alt+W, then ",") changes the
-- settings: a colour, a table and a list of texts, whose entries have a row each, and a folder.

local ecs = require("ecs")
local draw = require("draw")

local shown = {} -- the name and the title of the shape of every open panel, by its handle

-- a panel's tab shows its shape's title, the user's or its own, and the colour, so the user sees the settings change
local function retitle(panel)
  local shape = shown[panel]
  panel.title = (ecs.setting.get("shapes.titles")[shape.name] or shape.title) .. ", " .. ecs.setting.get("shapes.color")
  panel:redraw()
end

local function retitleAll()
  for panel in pairs(shown) do
    retitle(panel)
  end
end

-- the settings window lists each setting with its description, and checks what the user types against its type
ecs.setting.declare({
  name = "color",
  type = "color",
  description = "Colour of the shapes",
  default = "#A3BE8C",
  changed = retitleAll,
})
ecs.setting.declare({ name = "titles", type = "table", description = "Your own title for a shape, by its name: square or frame", changed = retitleAll })
ecs.setting.declare({ name = "lines", type = "list", description = "The lines of text above each shape", changed = retitleAll })
-- a limit that min and max cannot say is a check of the plugin's own, which gives true, or why it refuses the value
ecs.setting.declare({
  name = "grid",
  type = "integer",
  description = "Size of the grid that shapes stand on: a power of two",
  default = 8,
  check = function(size) return size > 0 and bit.band(size, size - 1) == 0 or "it must be a power of two" end,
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
      shown[panel] = { name = localName, title = title }
      retitle(panel)
      return { panel = panel }
    end,
    destroy = function(state)
      shown[state.panel] = nil
    end,
    draw = function(_, surface)
      surface:fill(0, 0, surface.width, surface.height, "#2E3440")
      drawShape(surface, ecs.setting.get("shapes.color"))
      draw.text(surface, draw.font("ui"), table.concat(ecs.setting.get("shapes.lines"), "\n"), 12, 12, 14, "#D8DEE9")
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

-- Lists with columns, whose items stand beside each other as tiles: a shelf of colours, four in a row, above a palette of a thousand, as many beside
-- each other as fit. The arrows choose in all four ways, and go on from the shelf to the palette. In the palette, Ctrl and Shift choose several
-- colours, and a double click or Return puts one on the shelf, where a drag gives it another place.

local ecs = require("ecs")
local ui = require("ui")

local STYLES = ui.styles()

local COLORS = 1000
local SEEN = 40 -- how many tiles of each list a test sees

-- each panel's state is an object of Tiles, whose functions are methods
local Tiles = {}
Tiles.__index = Tiles

function Tiles.create(panel)
  panel:acceptDrops({ "example.color" })
  -- the numbers of the shelf's colours, in its order, and the chosen one's place; and the numbers of those chosen in the palette, the first in front
  -- how many presses and arrows chose in the palette, and how many of them chose something else
  return setmetatable({ panel = panel, shelf = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10 }, place = 1, chosen = {}, presses = 0, changes = 0, scale = 1 }, Tiles)
end

local function colorOf(number)
  return ("#%02X%02X%02X"):format(number * 53 % 256, number * 97 % 256, number * 29 % 256)
end

-- a tile: a colour with room around it, where the list shows that it is chosen, or under the pointer
local function tile(id, number)
  return ui.column({ id = id, padding = 3 }, { ui.column({ height = 24, background = colorOf(number) }) })
end

-- onSelect gets how a press chose: alone, with Ctrl, or with Shift, which gives the items from the one chosen first to the pressed one. It runs also for
-- a press on what is chosen already
function Tiles:choose(number, how, between)
  local was = table.concat(self.chosen, " ")

  if how == "range" then
    self.chosen = between
  elseif how == "toggle" then
    local others = {}

    for _, other in ipairs(self.chosen) do
      others[#others + 1] = other ~= number and other or nil
    end

    if #others == #self.chosen then
      table.insert(others, 1, number)
    end

    self.chosen = others
  else
    self.chosen = { number }
  end

  self.presses += 1
  self.changes += table.concat(self.chosen, " ") ~= was and 1 or 0
end

-- a colour of the shelf dropped before or after another one, at its left or its right half, stands there
function Tiles:move(from, place, where)
  local number = table.remove(self.shelf, from)
  local to = (place or #self.shelf + 1) - (place and from < place and 1 or 0) + (where == "after" and 1 or 0)
  table.insert(self.shelf, to, number)
  self.place = to
end

function Tiles:view(surface)
  self.scale = surface.scale
  local shelf, palette = {}, {}

  for i, number in ipairs(self.shelf) do
    shelf[i] = tile("shelf:" .. i, number)
  end

  -- a long list builds the items in view and near it; it knows its columns from its last show
  local first, last = ui.range(self.panel, "palette", COLORS)
  self.built = last - first + 1

  for number = first, last do
    palette[#palette + 1] = tile("palette:" .. number, number)
  end

  return ui.column({ style = STYLES.view }, {
    -- columns says how many stand beside each other, and they share the list's width
    ui.list({
      id = "shelf", columns = 4, gap = 4, maxHeight = 160, grow = 0, selected = self.place,
      onSelect = function(place)
        self.place = place
      end,
      onDrag = function(place)
        return "example.color", place
      end,
      onDrop = function(place, where, _, from)
        self:move(from, place, where)
      end,
    }, shelf),
    ui.separator(),
    -- columnWidth says how wide each is, and as many stand beside each other as fit
    ui.list({
      id = "palette", columnWidth = 40, gap = 4, count = COLORS, first = first, selected = self.chosen,
      onSelect = function(number, how, between)
        self:choose(number, how, between)
      end,
      onOpen = function(number)
        self.shelf[#self.shelf + 1] = number
      end,
    }, palette),
  })
end

-- what a test reads of the panel: the choices, how often the palette's was pressed and changed, which list has the keys, how many tiles of the palette
-- are built, and where tiles are, in pixels: the lists' first ones, and the one chosen first
function Tiles:testState()
  local rects, chosen, ids = {}, {}, { "shelf", "palette", "palette:" .. (self.chosen[1] or 1) }

  for i = 1, SEEN do
    ids[#ids + 1] = "shelf:" .. i
    ids[#ids + 1] = "palette:" .. i
  end

  for _, id in ipairs(ids) do
    local rect = ui.rect(self.panel, id)
    rects[id] = rect and { x = rect.x * self.scale, y = rect.y * self.scale, width = rect.width * self.scale, height = rect.height * self.scale }
  end

  for i, number in ipairs(self.chosen) do
    chosen[i] = number
  end

  table.sort(chosen)
  return {
    shelf = self.shelf, place = self.place, chosen = chosen, first = self.chosen[1], presses = self.presses, changes = self.changes, built = self.built, rects = rects,
    -- whether an element, or one in it, has the keys
    keys = ui.hasKeys(self.panel, "shelf") and "shelf" or ui.hasKeys(self.panel, "palette") and "palette" or nil,
  }
end

ecs.panel.registerType(ui.panelType({
  name = "panel",
  title = "Tiles",
  create = Tiles.create,
  view = Tiles.view,
  testState = Tiles.testState,
}))

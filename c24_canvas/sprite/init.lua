-- A picture of a few pixels, painted one by one: ui's canvas moves and zooms it, and tells the plugin where it is, and the plugin draws it in the
-- picture's own pixels and finds the one that a click is on. An image of draw may be given to ui.canvas in place of nil, which ui draws then.

local ecs = require("ecs")
local draw = require("draw")
local gpu = require("gpu")
local ui = require("ui")

-- the picture at first, a row a line: a heart
local HEART = {
  "..##..##..",
  ".########.",
  ".########.",
  "..######..",
  "...####...",
  "....##....",
}
local WIDTH, HEIGHT = #HEART[1], #HEART

---@class sprite.Sprite
---@field panel ecs.Panel
---@field pixels boolean[] row after row
local Sprite = {}
Sprite.__index = Sprite

function Sprite.create(panel)
  local pixels = {}

  for i = 1, WIDTH * HEIGHT do
    local column, row = (i - 1) % WIDTH + 1, math.floor((i - 1) / WIDTH) + 1
    pixels[i] = HEART[row]:sub(column, column) == "#"
  end

  return setmetatable({ panel = panel, pixels = pixels }, Sprite)
end

-- draws the pixels at the room's place and zoom: a pixel's left is at room.x + (column - room.left) * room.zoom
function Sprite:draw(surface, room)
  local painter = surface.type == "gpu" and gpu or draw
  painter.fill(surface, room.x - room.left * room.zoom, room.y - room.top * room.zoom, WIDTH * room.zoom, HEIGHT * room.zoom, "field")

  for i, on in ipairs(self.pixels) do
    if on then
      local column, row = (i - 1) % WIDTH, math.floor((i - 1) / WIDTH)
      painter.fill(surface, room.x + (column - room.left) * room.zoom, room.y + (row - room.top) * room.zoom, room.zoom, room.zoom, "error")
    end
  end
end

function Sprite:view(surface)
  self.scale = surface.scale

  return ui.canvas(nil, {
    id = "picture",
    contentWidth = WIDTH,
    contentHeight = HEIGHT,
    fitZoom = 64,
    maxZoom = 128,
    onDraw = function(drawn, room)
      self:draw(drawn, room)
    end,
  })
end

-- the presses that do not move the canvas are the plugin's: one on a pixel paints it, or takes it away
function Sprite:event(event)
  local room = ui.room(self.panel, "picture")

  if event.type == "pointerDown" and event.button == 1 and room then
    local column = math.floor((event.x / self.scale - room.x) / room.zoom + room.left)
    local row = math.floor((event.y / self.scale - room.y) / room.zoom + room.top)

    if column >= 0 and column < WIDTH and row >= 0 and row < HEIGHT then
      local i = row * WIDTH + column + 1
      self.pixels[i] = not self.pixels[i]
      self.panel:redraw()
    end
  elseif event.type == "keyDown" and event.key == "F" then
    ui.fit(self.panel, "picture")
  end
end

-- the room in the panel's pixels, and the picture, which the checks read
function Sprite:testState()
  local room, rows = ui.room(self.panel, "picture"), {}

  for row = 1, HEIGHT do
    rows[row] = ""

    for column = 1, WIDTH do
      rows[row] = rows[row] .. (self.pixels[(row - 1) * WIDTH + column] and "#" or ".")
    end
  end

  return {
    rows = rows,
    room = room and { x = room.x * self.scale, y = room.y * self.scale, width = room.width * self.scale, height = room.height * self.scale, left = room.left,
      top = room.top, zoom = room.zoom * self.scale },
  }
end

ecs.panel.registerType(ui.panelType({
  name = "panel",
  title = "Sprite",
  create = Sprite.create,
  view = Sprite.view,
  event = Sprite.event,
  testState = Sprite.testState,
}))

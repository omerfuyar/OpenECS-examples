-- A song of a minute and a half under a ruler of its time: ui's timeline draws the ruler, the marks of the song's parts and the line where it is, and
-- keeps what part of it shows; the plugin draws the song's loudness in the room that the timeline leaves it, and keeps the length, the marks and the place.

local ecs = require("ecs")
local draw = require("draw")
local gpu = require("gpu")
local ui = require("ui")

local LENGTH = 90
-- a bar of the drawn loudness, and the room to the next, in layout units
local BAR, STEP = 3, 4

---@class song.Song
---@field panel ecs.Panel
---@field at number where the song is, in seconds
---@field marks table[] ui.timeline's marks
---@field dragging boolean whether the ruler is dragged
---@field submitted integer how many drags of a mark ended
---@field pressed string|integer|nil the mark that was pressed last
---@field drawn table? ui.timeline's room that was drawn last
local Song = {}
Song.__index = Song

function Song.create(panel)
  return setmetatable({
    panel = panel, at = 30, dragging = false, submitted = 0,
    marks = {
      { id = "verse", at = 10, color = "accent" },
      { id = "chorus", at = 40, color = "info", tooltip = "Where everybody sings" },
      -- its flag stands before its time, as it ends what is before it
      { id = "end", at = 80, before = true },
      { id = "start", at = 0, color = "textDim", fixed = true },
    },
  }, Song)
end

-- how loud the song is at a time, from 0 to 1, which stands for a real song's sound
local function loudness(time)
  return 0.5 + 0.3 * math.sin(time * 0.7) * math.cos(time * 0.11) + 0.15 * math.sin(time * 9.1)
end

-- the bars, each at its own time, so they stay on it while the view moves and zooms; the room clips them
local function drawBars(surface, room)
  local painter = surface.type == "gpu" and gpu or draw
  local every = STEP / room.zoom

  for i = math.max(0, math.floor(room.left / every)), math.ceil((room.left + room.width / room.zoom) / every) do
    if i * every < LENGTH then
      local height = loudness(i * every) * room.height
      painter.fill(surface, room.x + (i * every - room.left) * room.zoom, room.y + (room.height - height) / 2, BAR, height, "selected")
    end
  end
end

function Song:move(id, at)
  for _, mark in ipairs(self.marks) do
    if mark.id == id then
      mark.at = at
    end
  end

  self.panel:redraw()
end

function Song:view(surface)
  self.scale = surface.scale

  return ui.column({ grow = 1 }, {
    ui.row({ style = ui.styles().bar }, { ui.text(("%.1f s of %d s"):format(self.at, LENGTH), { id = "time" }) }),
    ui.timeline(self.marks, {
      id = "strip",
      length = LENGTH,
      at = self.at,
      onDraw = function(drawn, room)
        self.drawn = room
        drawBars(drawn, room)
      end,
      onSeek = function(time, dragging)
        self.at, self.dragging = time, dragging
        self.panel:redraw()
      end,
      -- a mark follows its drag as the plugin gives it back its new time; the release ends the drag, or Escape, which gives the time it started from
      onChange = function(id, at)
        self:move(id, at)
      end,
      onSubmit = function(id, at)
        self.submitted = self.submitted + 1
        self:move(id, at)
      end,
      onSelect = function(id)
        self.pressed = id
      end,
    }),
  })
end

-- the room is the plugin's own, so a press in it comes here: it goes to its time too, which ui.room's place and zoom tell
function Song:event(event)
  local room = ui.room(self.panel, "strip")

  if event.type == "pointerDown" and event.button == 1 and room then
    local x, y = event.x / self.scale, event.y / self.scale

    if x >= room.x and x < room.x + room.width and y >= room.y and y < room.y + room.height then
      self.at = math.max(0, math.min(LENGTH, room.left + (x - room.x) / room.zoom))
      self.panel:redraw()
    end
  elseif event.type == "keyDown" and event.key == "F" then
    ui.fit(self.panel, "strip")
  end
end

-- the rectangles of the strip and of its marks' flags, in the panel's pixels, and what the checks read
function Song:testState()
  local rects, marks = {}, {}

  local function save(id, rect)
    rects[id] = rect and { x = rect.x * self.scale, y = rect.y * self.scale, width = rect.width * self.scale, height = rect.height * self.scale }
  end

  save("strip", ui.rect(self.panel, "strip"))
  save("room", ui.room(self.panel, "strip"))

  for _, mark in ipairs(self.marks) do
    -- a mark's flag has the strip's id and its own
    save(mark.id, ui.rect(self.panel, "strip:" .. mark.id))
    marks[mark.id] = mark.at
  end

  local room = ui.room(self.panel, "strip")
  return { rects = rects, marks = marks, at = self.at, dragging = self.dragging, submitted = self.submitted, pressed = self.pressed,
    left = room and room.left, zoom = room and room.zoom * self.scale, drawn = self.drawn ~= nil }
end

ecs.panel.registerType(ui.panelType({
  name = "panel",
  title = "Song",
  create = Song.create,
  view = Song.view,
  event = Song.event,
  testState = Song.testState,
}))

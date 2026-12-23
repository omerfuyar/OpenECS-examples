-- Sketch in Lua: canvases to draw on with the mouse, and a clock. The sketch_c plugin does the same in C, so the two can be compared.

local ecs = require("ecs")
local buffer = require("string.buffer")

local NAME = ecs.plugin.name

-- makes the full name of a name of this plugin, such as "sketch_lua.canvas", to look it up; declaring takes the local name alone
local function name(localName)
  return NAME .. "." .. localName
end

-- colours a brush can have, as 0xAARRGGBB numbers, and their names in the setting sketch_lua.brushColor
-- strokes keep numbers, which the PPM export and the clipboard that sketch_c shares need; the surface takes colours as texts
local COLOR_NAMES = { "white", "red", "green", "blue", "yellow" }
local COLORS = { white = 0xFFECEFF4, red = 0xFFBF616A, green = 0xFFA3BE8C, blue = 0xFF5E81AC, yellow = 0xFFEBCB8B }
local BACKGROUND = 0xFF2E3440
local CLOCK_HAND = 0xFF88C0D0

-- a colour number as the text the surface takes, such as "#ECEFF4FF"
-- each colour's text is made once and kept, as a draw sets many pixels of few colours, and each call from Lua to the core has a cost
local hexTexts = {}

local function hex(color)
  local text = hexTexts[color]

  if text == nil then
    text = ("#%06X%02X"):format(color & 0xFFFFFF, (color >> 24) & 0xFF)
    hexTexts[color] = text
  end

  return text
end

-- the clipboard type of strokes; both sketch plugins use it, so strokes copied in one paste into the other
local CLIPBOARD_TYPE = "application/x-openecs-strokes"

-- version of the saved state of a canvas, and of the plugin's own state
local STATE_VERSION = 1

local MIN_SIZE, MAX_SIZE = 1, 64

-- the brush chip at the canvas's top left, in its surface pixels: a square in the brush's colour, a control that opens the canvas's menu, which
-- the core's grip does not cover (panel:setControls)
local CHIP = { x = 8, y = 2, width = 20, height = 20 }

local canvases = {}       -- every open canvas's state, by its panel handle
local openCanvases = 0   -- counted from the core's events
local total, saves = 0, 0 -- strokes drawn and canvases saved in every session; the plugin's own state

local function clamp(value, low, high)
  return math.max(low, math.min(high, value))
end

-- strokes ---------------------------------------------------------------

-- paints strokes by calling plot(x, y, count, color) for each run of pixels in a row: dabs at every point, and between points every half brush
-- a run is one call, so the draw makes one call to the core for each row of a dab, not one for each pixel
-- it starts at the point at index first of the stroke at index from, so a draw can paint only what is new; the first of each stroke if missing
local function paint(width, height, strokes, plot, from, first)
  for s = from or 1, #strokes do
    local stroke = strokes[s]
    local radius = stroke.size / 2
    local step = stroke.size > 2 and stroke.size / 2 or 1
    local points = stroke.points

    local function dab(cx, cy)
      for y = math.max(0, math.floor(cy - radius)), math.min(height - 1, math.ceil(cy + radius)) do
        local dy = y + 0.5 - cy
        local first, last

        -- a row of a circle is one run: from the first pixel inside it to the last
        for x = math.max(0, math.floor(cx - radius)), math.min(width - 1, math.ceil(cx + radius)) do
          local dx = x + 0.5 - cx

          if dx * dx + dy * dy <= radius * radius then
            first = first or x
            last = x
          end
        end

        if first then
          plot(first, y, last - first + 1, stroke.color)
        end
      end
    end

    for p = s == from and first or 1, #points - 1, 2 do
      local x, y = points[p], points[p + 1]
      dab(x, y)

      if p + 3 <= #points then
        local dx, dy = points[p + 2] - x, points[p + 3] - y
        local steps = math.floor(math.sqrt(dx * dx + dy * dy) / step)

        for k = 1, steps - 1 do
          dab(x + dx * k / steps, y + dy * k / steps)
        end
      end
    end
  end
end

-- writes strokes as text, one stroke per line: "size color x y x y ..."; the clipboard uses it
local function strokesToText(strokes)
  local lines = {}

  for _, stroke in ipairs(strokes) do
    local line = { stroke.size, stroke.color }

    for _, number in ipairs(stroke.points) do
      line[#line + 1] = ("%.1f"):format(number)
    end

    lines[#lines + 1] = table.concat(line, " ") .. "\n"
  end

  return table.concat(lines)
end

-- each panel's state is an object of Canvas, whose functions are methods
local Canvas = {}
Canvas.__index = Canvas

-- reads strokes written by strokesToText, and adds them to a canvas; gives how many it read
function Canvas:strokesFromText(text)
  local added = 0

  for line in text:gmatch("[^\n]+") do
    local numbers = {}

    for number in line:gmatch("%S+") do
      numbers[#numbers + 1] = tonumber(number)
    end

    local size, color = numbers[1], numbers[2]

    if size and color and size >= MIN_SIZE and size <= MAX_SIZE then
      local stroke = { size = math.floor(size), color = math.floor(color), points = {} }

      for i = 3, #numbers - 1, 2 do
        stroke.points[#stroke.points + 1] = numbers[i]
        stroke.points[#stroke.points + 1] = numbers[i + 1]
      end

      table.insert(self.strokes, stroke)
      added += 1
    end
  end

  return added
end

-- reads a whole file; nil if it cannot be read
local function readFile(path)
  local file = io.open(path, "rb")
  local text = file and file:read("a")

  if file then
    file:close()
  end

  return text
end

-- canvas ----------------------------------------------------------------

local function findCanvas(panel)
  local canvas = canvases[panel]

  if not canvas then
    ecs.log.warn("That panel is not a sketch_lua canvas.")
  end

  return canvas
end

-- the brush's size, which the setting's limits keep from MIN_SIZE to MAX_SIZE
local function settingSize()
  return ecs.setting.get(name("brushSize"))
end

local function settingColor()
  return COLORS[ecs.setting.get(name("brushColor"))] or COLORS.white
end

-- shows the number of strokes in the canvas's title
function Canvas:canvasTitle()
  self.panel.title = ("Lua self (%d)"):format(#self.strokes)
end

-- shows how many changes the canvas has since its last save in a badge after its title, in the theme's warning colour; none once it is saved
function Canvas:canvasBadge()
  self.panel:setBadge(self.changes > 0 and tostring(self.changes) or nil, "warning")
end

-- marks a canvas changed: unsaved, retitled, badged and redrawn
function Canvas:canvasChanged()
  self.unsaved = true
  self.changes += 1
  self.panel.unsaved = true
  self:canvasTitle()
  self:canvasBadge()
  self.panel:redraw()
end

-- tells subscribers that a canvas has a new stroke
function Canvas:emitStroke()
  ecs.event.emit(name("strokeAdded"), { panel = self.panel.id, strokes = #self.strokes })
end

-- adds dropped strokes to a canvas: strokes or text in the format of copy, or the strokes of each dropped file
function Canvas:dropStrokes(dataType, value)
  local added = 0

  if dataType == "file-list" then
    for _, path in ipairs(value) do
      added += self:strokesFromText(readFile(path) or "")
    end
  else
    added = self:strokesFromText(value)
  end

  ecs.log.info(("Dropped %d strokes."):format(added))

  if added > 0 then
    self:canvasChanged()
  end
end

-- redraws every canvas when a brush setting changes
local function brushChanged()
  for _, canvas in pairs(canvases) do
    canvas.panel:redraw()
  end

  ecs.log.debug(("The brush is %d, %s."):format(settingSize(), ecs.setting.get(name("brushColor"))))
end

ecs.setting.declare({
  name = "brushSize",
  type = "integer",
  description =
  "Size of the brush, in pixels; the wheel over a canvas changes it",
  default = 6,
  min = MIN_SIZE,
  max = MAX_SIZE,
  changed = brushChanged
})
ecs.setting.declare({
  name = "brushColor",
  type = "choice",
  description = "Colour of the brush",
  default =
  "white",
  choices = COLOR_NAMES,
  changed = brushChanged
})
ecs.setting.declare({
  name = "reminderSeconds",
  type = "number",
  description =
  "How often a canvas with unsaved strokes says so",
  default = 30.0,
  min = 1 -- a side that is not given is open
})

function Canvas.create(panel, saved, version)
  local canvas = setmetatable({ panel = panel, strokes = {}, drawing = false, unsaved = false, changes = 0, width = 0, height = 0 }, Canvas)

  -- strokes = { { size = 6, color = 0xFFECEFF4, points = { x, y, ... } }, ... }; older versions are not read
  if version == STATE_VERSION and saved and saved.strokes then
    for _, stroke in ipairs(saved.strokes) do
      table.insert(canvas.strokes,
        { size = stroke.size or 6, color = stroke.color or COLORS.white, points = stroke.points or {} })
    end
  end

  canvases[panel] = canvas
  canvas:canvasTitle()

  -- a canvas takes strokes dragged from a canvas, text in their format, and files of it
  panel:acceptDrops({ CLIPBOARD_TYPE, "text", "file-list" })
  panel:setControls({ CHIP })

  -- the plugin owns the timer, so destroy stops it
  canvas.reminder = ecs.timer.start(ecs.setting.get(name("reminderSeconds")), true, function()
    if canvas.unsaved then
      ecs.log.info(panel.title .. " has unsaved strokes.")
    end
  end)

  return canvas
end

function Canvas:destroy()
  self.reminder:stop()
  canvases[self.panel] = nil
end

-- paints the brush chip in the colour of the canvas's brush
function Canvas:paintChip(surface)
  surface:fill(CHIP.x, CHIP.y, CHIP.width, CHIP.height, hex(self.brush and self.brush.color or settingColor()))
end

function Canvas:draw(surface)
  self.width, self.height = surface.width, surface.height
  local strokes, painted = self.strokes, self.painted

  -- the surface keeps the last picture, so while the strokes only grew, the draw paints from the last point it painted, and tells the core that part
  if surface.kept and painted and painted.strokes == strokes and painted.count <= #strokes then
    local stroke = strokes[painted.count]
    local left, top, right, bottom = surface.width, surface.height, -1, -1

    paint(surface.width, surface.height, strokes, function(x, y, count, color)
      surface:fill(x, y, count, 1, hex(color))
      left, top, right, bottom = math.min(left, x), math.min(top, y), math.max(right, x + count), math.max(bottom, y + 1)
    end, math.max(painted.count, 1), stroke and math.max(painted.points - 1, 1) or 1)

    if right < 0 then
      surface:changed(0, 0, 0, 0) -- nothing new
    else
      -- the chip is painted again over a new stroke, and its rectangle changed with it
      self:paintChip(surface)
      left, top = math.min(left, CHIP.x), math.min(top, CHIP.y)
      right, bottom = math.max(right, CHIP.x + CHIP.width), math.max(bottom, CHIP.y + CHIP.height)
      surface:changed(left, top, right - left, bottom - top)
    end
  else
    surface:fill(0, 0, surface.width, surface.height, hex(BACKGROUND))

    paint(surface.width, surface.height, strokes, function(x, y, count, color)
      surface:fill(x, y, count, 1, hex(color))
    end)
    self:paintChip(surface)
  end

  -- the strokes and points painted; clearing the canvas gives it a new table of strokes, which paints it all again
  local last = strokes[#strokes]
  self.painted = { strokes = strokes, count = #strokes, points = last and #last.points or 0 }
end

function Canvas:event(event)
  local panel = self.panel

  if event.type == "pointerDown" and event.button == 1 and event.shift then
    -- Shift and a press drag the canvas's strokes, in the text format of copy
    if not panel:startDrag(CLIPBOARD_TYPE, strokesToText(self.strokes)) then
      ecs.log.warn("Cannot drag the strokes.")
    end
  elseif event.type == "pointerDown" and (event.button == 3 or (event.button == 1 and event.x >= CHIP.x and event.x < CHIP.x + CHIP.width
        and event.y >= CHIP.y and event.y < CHIP.y + CHIP.height)) then
    -- a right press, or a left one on the brush chip, opens the core's menu at the pointer, with the canvas's own functions, which run on it;
    -- an entry without a label shows its function's description and keys. The menu takes the release, and the canvas still gets its pointerUp
    panel:openMenu({ { run = name("clear") }, { run = name("export") } })
  elseif event.type == "pointerDown" and event.button == 1 then
    local brush = self.brush
    table.insert(self.strokes,
      { size = brush and brush.size or settingSize(), color = brush and brush.color or settingColor(), points = { event.x, event.y } })
    self.drawing = true
    panel:redraw()
  elseif event.type == "pointerMove" and self.drawing then
    local points = self.strokes[#self.strokes].points
    points[#points + 1] = event.x
    points[#points + 1] = event.y
    panel:redraw()
  elseif event.type == "pointerUp" and self.drawing then
    self.drawing = false
    self:canvasChanged()
    self:emitStroke()
  elseif event.type == "wheel" and event.scrollY ~= 0 then
    -- the wheel changes the setting, so every canvas and the settings window see the new size; a wheel across, as Shift gives, does not
    local ok = ecs.setting.set(name("brushSize"),
      clamp(settingSize() + (event.scrollY > 0 and 1 or -1), MIN_SIZE, MAX_SIZE))

    if not ok then
      ecs.log.warn("Cannot change the brush size.")
    end
  elseif event.type == "focused" or event.type == "unfocused" then
    ecs.log.debug(("%s is %s."):format(panel.title, event.type))
  elseif event.type == "shown" or event.type == "resized" then
    ecs.log.debug(("%s is %s at %.0fx%.0f."):format(panel.title, event.type, event.width, event.height))
  elseif event.type == "hidden" then
    ecs.log.debug(panel.title .. " is hidden.")
  elseif event.type == "drop" then
    self:dropStrokes(event.dataType, event.value)
  end
end

function Canvas:saveState()
  return { strokes = self.strokes }
end

-- saves a canvas's unsaved work; its strokes are already in its saved state, so saving only counts it
function Canvas:save()
  self.unsaved = false
  self.changes = 0
  saves += 1
  self.panel.unsaved = false
  self:canvasBadge()
  ecs.log.info(self.panel.title .. " is saved.")
  return true
end

ecs.panel.registerType({
  name = "canvas",
  title = "Lua canvas",
  stateVersion = STATE_VERSION,

  create = Canvas.create,

  destroy = Canvas.destroy,

  draw = Canvas.draw,

  event = Canvas.event,

  saveState = Canvas.saveState,

  save = Canvas.save,
})

-- clock -----------------------------------------------------------------

-- a dark face with twelve marks and a hand that turns once a minute; a continuous panel, so it is drawn every frame

-- each panel's state is an object of Clock, whose functions are methods
local Clock = {}
Clock.__index = Clock

function Clock.create(panel)
  return setmetatable({ panel = panel, time = 0, shownSeconds = -1 }, Clock)
end

function Clock:draw(surface, seconds)
  self.time += seconds
  local width, height = surface.width, surface.height
  surface:fill(0, 0, width, height, hex(BACKGROUND))

  local cx, cy = width / 2, height / 2
  local radius = math.min(cx, cy) * 0.8

  -- the marks and the hand are dots along lines from the centre
  for mark = 0, 11 do
    local angle = mark * math.pi / 6
    local x, y = math.floor(cx + math.sin(angle) * radius), math.floor(cy - math.cos(angle) * radius)

    surface:fill(x - 2, y - 2, 5, 5, hex(COLORS.white))
  end

  local angle = (self.time % 60) / 60 * 2 * math.pi

  for t = 0, radius - 1 do
    surface:setPixel(math.floor(cx + math.sin(angle) * t), math.floor(cy - math.cos(angle) * t), hex(CLOCK_HAND))
  end

  -- the title changes once a second, not every frame
  local whole = math.floor(self.time)

  if whole ~= self.shownSeconds then
    self.panel.title = ("Lua clock %d:%02d"):format(math.floor(whole / 60), whole % 60)
    self.shownSeconds = whole
  end
end

ecs.panel.registerType({
  name = "clock",
  title = "Lua clock",
  continuous = true,

  create = Clock.create,

  draw = Clock.draw,
})

-- export ----------------------------------------------------------------

-- paints a canvas into a PPM image; Lua never runs on worker threads, so this runs on the main thread
function Canvas:canvasPpm()
  local width, height = self.width, self.height
  local pixels = {}

  for i = 1, width * height do
    pixels[i] = BACKGROUND
  end

  paint(width, height, self.strokes, function(x, y, count, color)
    for i = y * width + x + 1, y * width + x + count do
      pixels[i] = color
    end
  end)

  -- the image grows in a string.buffer: reserve gives room for a row's bytes, as an FFI pointer, and commit adds what was written there
  local ppm = buffer.new():putf("P6\n%d %d\n255\n", width, height)

  for y = 0, height - 1 do
    local bytes = ppm:reserve(width * 3)

    for x = 0, width - 1 do
      local color = pixels[y * width + x + 1]
      bytes[x * 3], bytes[x * 3 + 1], bytes[x * 3 + 2] = (color >> 16) & 0xFF, (color >> 8) & 0xFF, color & 0xFF
    end

    ppm:commit(width * 3)
  end

  return ppm
end

-- the file of the last export, where import's dialog starts: an open dialog given a file starts in its folder (OpenECS DESIGN 7.7)
local lastExport

local function exportChosen(id, files)
  local panel = ecs.layout.findPanel(id)
  local canvas = panel and files and canvases[panel]

  if not panel or not canvas or canvas.width <= 0 then
    return
  end

  lastExport = files[1]
  -- the canvas is painted and written at once; sketch_c does both on a worker thread
  local image = canvas:canvasPpm()
  ecs.log.debug(("Canvas %d is painted; writing %s."):format(id, files[1]))
  local file = io.open(files[1], "wb")
  local written = file and file:write(image) and file:close()

  if written then
    ecs.log.info(("%s was exported to %s."):format(panel.title, files[1]))
  else
    ecs.log.warn(("%s could not be exported to %s."):format(panel.title, files[1]))
  end
end

-- services --------------------------------------------------------------

local services = {}

function services.strokeCount(panel)
  local canvas = findCanvas(panel)
  return canvas and #canvas.strokes or 0
end

-- clears a canvas; if it has unsaved strokes, the user is asked first
function services.clear(panel)
  local canvas = findCanvas(panel)

  if not canvas or #canvas.strokes == 0 then
    return
  end

  -- without a dialog, the canvas is cleared
  if canvas.unsaved then
    local button = ecs.dialog.showMessage("Clear canvas", "This canvas has unsaved strokes. Clear them?", { "Clear", "Keep" })

    if button == 2 then
      return
    end
  end

  canvas.strokes = {}
  canvas:canvasChanged()
end

function services.export(panel)
  if not findCanvas(panel) then
    return
  end

  local id = panel.id
  local shown = ecs.dialog.show(
    { type = "saveFile", filters = { { name = "PPM images", pattern = "ppm" } }, location = "canvas.ppm" },
    function(files)
      exportChosen(id, files)
    end)

  if not shown then
    ecs.log.warn("Cannot show the export dialog.")
  end
end

function services.copy(panel)
  local canvas = findCanvas(panel)

  if canvas and ecs.clipboard.setData(CLIPBOARD_TYPE, strokesToText(canvas.strokes)) then
    ecs.log.info(("Copied %d strokes."):format(#canvas.strokes))
  end
end

-- pastes strokes from the clipboard: strokes data if there is some, otherwise text in the same format
function services.paste(panel)
  local canvas = findCanvas(panel)

  if not canvas then
    return
  end

  local text = ecs.clipboard.getData(CLIPBOARD_TYPE) or ecs.clipboard.getText() or ""
  local added = canvas:strokesFromText(text)
  ecs.log.info(("Pasted %d strokes."):format(added))

  if added > 0 then
    canvas:canvasChanged()
  end
end

-- opens a canvas with the strokes of a file in the text format of copy; the function a preset opens files with
function services.open(path)
  local text = readFile(path)
  local panel = text and ecs.layout.open(name("canvas"))
  local canvas = panel and findCanvas(panel)

  if not canvas then
    ecs.log.warn(("Cannot open '%s'."):format(path))
    return
  end

  local added = canvas:strokesFromText(text)
  ecs.log.info(("Opened %d strokes from '%s'."):format(added, path))
  canvas:canvasTitle()
  canvas.panel:redraw()
end

-- opens a canvas with the strokes of a file that the system's open dialog chooses, which starts where the last export went
function services.import()
  local shown = ecs.dialog.show({ type = "openFile", filters = { { name = "Strokes", pattern = "txt" } }, location = lastExport }, function(files)
    if files and files[1] then
      services.open(files[1])
    end
  end)

  if not shown then
    ecs.log.warn("Cannot show the import dialog.")
  end
end

function services.openBeside(panel)
  local opened = ecs.layout.open(name("canvas"), nil, panel, "right")

  if not opened then
    ecs.log.warn("Cannot open a canvas.")
  end
end

-- focuses an open canvas of the current workspace, or opens one in it, as a menu entry that shows a panel does: a canvas in another
-- workspace is left there
function services.showCanvas()
  local shown = ecs.layout.findByType(name("canvas"))

  if shown and shown.workspace == ecs.workspace.getCurrent() then
    ecs.layout.focus(shown)
  elseif not ecs.layout.open(name("canvas")) then
    ecs.log.warn("Cannot open a canvas.")
  end
end

-- moves every other canvas into the group of a panel, and focuses the panel
function services.gather(panel)
  for other in pairs(canvases) do
    if other ~= panel and not ecs.layout.move(other, panel, "center") then
      ecs.log.warn("Cannot move " .. other.title .. ".")
    end
  end

  ecs.layout.focus(panel)
end

-- closes every other canvas; each may ask about unsaved work
function services.closeOthers(panel)
  local closed = 0

  -- a closed canvas is destroyed after this call, so the table does not change while it is walked
  for other in pairs(canvases) do
    if other ~= panel and ecs.layout.close(other) then
      closed += 1
    end
  end

  return closed
end

-- draws in yellow for this run only, in the settings' run layer, which no file keeps; again, the brush's own colour comes back
local highlighting = false

function services.highlight()
  highlighting = not highlighting
  -- nil takes the run's values away, so the values of the layers below apply again
  if not ecs.setting.setForRun(name("brushColor"), highlighting and "yellow" or nil)
      or not ecs.setting.setForRun(name("brushSize"), highlighting and 12 or nil) then
    ecs.log.warn("Cannot change the brush for this run.")
  end
end

function services.nextWorkspace()
  -- the workspaces' numbers may have gaps, so the list gives the ones they have, in order
  local workspaces = ecs.workspace.list()
  local current = ecs.workspace.getCurrent()
  -- the first workspace after the current one, or the first of all after the last
  local next = workspaces[1]

  for _, workspace in ipairs(workspaces) do
    if workspace.number > current then
      next = workspace
      break
    end
  end

  ecs.workspace.switch(next.number)
  ecs.log.info(("Workspace %d, '%s'."):format(next.number, next.name))
end

-- calls a function with every open canvas and its number of strokes; the function is valid only during the call
function services.eachCanvas(fn)
  local count = 0

  for panel, canvas in pairs(canvases) do
    if fn then
      fn(panel, #canvas.strokes)
    end

    count += 1
  end

  return count
end

-- gives the number of strokes drawn in every session, and a table of numbers about the plugin
function services.stats()
  local own = 0

  -- the plugin's settings are counted from the list of every setting
  for _, setting in ipairs(ecs.setting.list() or {}) do
    if setting:sub(1, #NAME + 1) == NAME .. "." then
      own += 1
    end
  end

  local focus = ecs.layout.getFocus()
  return total,
      {
        canvases = openCanvases,
        strokes = total,
        saves = saves,
        settings = own,
        focus = focus and focus.id or 0,
        workspace =
            ecs.workspace.getCurrent()
      }
end

-- gives a canvas as a PPM image
function services.pixels(panel)
  local canvas = findCanvas(panel)
  return canvas and canvas.width > 0 and canvas:canvasPpm() or ""
end

-- makes a brush, which a canvas can use instead of the settings' brush
function services.brush(size, color)
  return ecs.handle.new("brush", { size = clamp(size, MIN_SIZE, MAX_SIZE), color = COLORS[color] or COLORS.white })
end

-- the canvas keeps the brush's value, so the brush lives while the canvas uses it
function services.useBrush(brush, panel)
  local canvas = findCanvas(panel)

  if canvas then
    -- nil gives the canvas the settings' brush again
    canvas.brush = brush and ecs.handle.value(brush, "brush")
  end
end

ecs.handle.registerType("brush")

ecs.service.register({
  strokeCount = { sig = "int(handle<ecs.panel>)", doc = "Counts a canvas's strokes", fn = services.strokeCount },
  clear = { sig = "void(handle<ecs.panel>)", doc = "Clear the canvas", fn = services.clear },
  export = { sig = "void(handle<ecs.panel>)", doc = "Export the canvas as an image", fn = services.export },
  copy = { sig = "void(handle<ecs.panel>)", doc = "Copy the canvas's strokes", fn = services.copy },
  paste = { sig = "void(handle<ecs.panel>)", doc = "Paste strokes", fn = services.paste },
  open = { sig = "void(string)", doc = "Open a canvas with the strokes of a file", fn = services.open },
  import = { sig = "void(handle<ecs.panel>)", doc = "Open a canvas with the strokes of a file that a dialog chooses", fn = services.import },
  openBeside = { sig = "void(handle<ecs.panel>)", doc = "Open a canvas beside this one", fn = services.openBeside },
  gather = { sig = "void(handle<ecs.panel>)", doc = "Gather every canvas into this group", fn = services.gather },
  showCanvas = { sig = "void()", doc = "Focus an open canvas of this workspace, or open one here", fn = services.showCanvas },
  closeOthers = { sig = "int(handle<ecs.panel>)", doc = "Close the other canvases", fn = services.closeOthers },
  nextWorkspace = { sig = "void()", doc = "Switch to the next workspace", fn = services.nextWorkspace },
  highlight = { sig = "void()", doc = "Draw in yellow for this run, or with the brush's own colour again", fn = services.highlight },
  stats = { sig = "int(out value)", doc = "Counts strokes, canvases and saves", fn = services.stats },
  eachCanvas = { sig = "int(fn<void(handle<ecs.panel>, int)>)", doc = "Calls a function with every canvas and its number of strokes", fn = services.eachCanvas },
  pixels = { sig = "buffer(handle<ecs.panel>)", doc = "Gives a canvas as a PPM image", fn = services.pixels },
  brush = { sig = "handle<sketch_lua.brush>(int, string)", doc = "Makes a brush of a size and a colour", fn = services.brush },
  useBrush = {
    sig = "void(handle<sketch_lua.brush>? brush, handle<ecs.panel>)", doc = "Makes a canvas draw with a brush, or with the settings' brush again for nil",
    fn = services.useBrush,
  },
})

-- default keys that work while a canvas has the focus; the canvas's menu, the menu named by the panel type, shows the same functions with
-- their keys, after the core's entries, in this order
for order, binding in ipairs({ { "Delete", "clear" }, { "Ctrl+E", "export" }, { "Ctrl+C", "copy" }, { "Ctrl+V", "paste" }, { "Ctrl+B", "openBeside" }, { "Ctrl+G", "gather" } }) do
  ecs.key.bind(name("canvas"), binding[1], name(binding[2]))
  ecs.menu.add(name("canvas"), { name(binding[2]), order = order })
end

-- as sketch_c, Ctrl+O imports, without an entry in the canvas's menu
ecs.key.bind(name("canvas"), "Ctrl+O", name("import"))

-- the plugin's own name as the scope binds a key for all of its panel types: Ctrl+H highlights while the canvas or the clock has the focus
ecs.key.bind(NAME, "Ctrl+H", name("highlight"))

-- events ----------------------------------------------------------------

ecs.event.declare("strokeAdded", "A canvas has a new stroke: { panel = id, strokes = count }")

local function onEvent(event, value)
  if event == name("strokeAdded") then
    total += 1
  elseif event == "ecs.panelOpened" and value.type == name("canvas") then
    openCanvases += 1
  elseif event == "ecs.panelClosed" and value.type == name("canvas") then
    openCanvases -= 1
  elseif event == "ecs.workspaceSwitched" then
    ecs.log.debug(("Workspace %d, '%s', is shown."):format(value.workspace, ecs.workspace.getName(value.workspace)))
  end
end

for _, event in ipairs({ name("strokeAdded"), "ecs.panelOpened", "ecs.panelClosed", "ecs.workspaceSwitched" }) do
  ecs.event.subscribe(event, onEvent)
end


-- logs the numbers of sketch_lua.stats now and then, and each canvas through sketch_lua.eachCanvas; a plugin timer
local eachCanvas = assert(ecs.service.get(name("eachCanvas"), "int(fn<void(handle<ecs.panel>, int)>)"))
local statsTimer = ecs.timer.start(60, true, function()
  local strokes, numbers = services.stats()
  ecs.log.debug(("%d strokes in all, %d canvases open."):format(strokes, numbers.canvases))
  eachCanvas(function(panel, count)
    ecs.log.debug(("%s has %d strokes."):format(panel.title, count))
  end)
end)

-- the plugin's own life: the numbers it keeps across sessions, and what it does before the program exits
ecs.plugin.register({
  stateVersion = STATE_VERSION,
  saveState = function()
    return { total = total, saves = saves }
  end,
  restoreState = function(state)
    total, saves = state and state.total or 0, state and state.saves or 0
    ecs.log.info(("Restored: %d strokes and %d saves so far."):format(total, saves))
  end,
  destroy = function()
    statsTimer:stop()
    ecs.log.info(("Goodbye after %d strokes."):format(total))
  end,
})

-- a service is called through its lookup like any other plugin would call it
local stats = assert(ecs.service.get(name("stats"), "int(out value)"))
ecs.log.debug("brushSize comes from the " .. ecs.setting.explain(name("brushSize")).layer .. " layer.")
local strokes, numbers = stats()
ecs.log.info(("Ready with %d settings; %d strokes so far."):format(numbers.settings, strokes))

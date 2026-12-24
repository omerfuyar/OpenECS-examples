-- A board of blocks and wires built with ui's board: numbers that are added and shown, and a frame behind the add. The plugin keeps the
-- blocks' and the frame's places, the wires and the chosen blocks; ui draws them where the board's view puts them, and gives the plugin what the
-- user did. Drag a block to move it, a frame's title to move it with the blocks inside it and its corner to size it, beside the blocks to
-- choose with a rectangle, from an output's pin to an input's to wire them; the wheel zooms, and the middle button moves the view.

local ecs = require("ecs")
local ffi = require("ffi")
local draw = require("draw")
local ui = require("ui")

-- the kinds of blocks: their titles, their colours, and their pins' names, inputs on the left and outputs on the right
local KINDS = {
  number = { title = "Number", color = "#3B5B7E", outs = { "value" } },
  add = { title = "Add", color = "#4E6B3A", ins = { "a", "b" }, outs = { "sum" } },
  show = { title = "Show", color = "#7A5233", ins = { "value" } },
}

-- what an add does with its inputs, which its dropdown chooses; only adding is built
local HOWS = { "adds", "adds again" }

-- the type of a pin's drag: the pin's id
local PIN = "board.pin"

-- a show's picture: a square of pixels made in memory, whose grey is what the show gets, a tenth of white for each 1
local PICTURE_SIDE = 16
local picturePixels = ffi.new("uint32_t[?]", PICTURE_SIDE * PICTURE_SIDE)

-- the blocks the board starts with, and their wires
local function startBlocks()
  return {
    { id = "one", kind = "number", x = 32, y = 32, value = 2 },
    { id = "two", kind = "number", x = 32, y = 160, value = 3 },
    { id = "add", kind = "add", x = 240, y = 80 },
    { id = "show", kind = "show", x = 432, y = 96 },
  }
end

-- the frames the board starts with: a titled box behind the add, which moves it with it
local function startFrames()
  return { { id = "adding", x = 224, y = 32, width = 176, height = 208, title = "Adding", color = "#4E6B3A" } }
end

local function startWires()
  return { { from = "one.value", to = "add.a" }, { from = "add.sum", to = "show.value" } }
end

local Board = {}
Board.__index = Board

function Board.create(panel)
  panel:acceptDrops({ PIN })
  return setmetatable({ panel = panel, blocks = startBlocks(), frames = startFrames(), wires = startWires(), chosen = {}, moves = 0, opened = nil, made = 0, scale = 1 },
    Board)
end

-- the block of an id, and its place in the list
function Board:block(id)
  for i, block in ipairs(self.blocks) do
    if block.id == id then
      return block, i
    end
  end
end

-- the frame of an id
function Board:frame(id)
  for _, frame in ipairs(self.frames) do
    if frame.id == id then
      return frame
    end
  end
end

-- what an output gives: a number's value, an add's sum of what its inputs get, nil for an input that has no wire
function Board:valueOf(pin)
  local id, name = pin:match("^(.*)%.([^.]*)$")
  local block = self:block(id)

  if not block then
    return nil
  elseif block.kind == "number" then
    return block.value
  elseif block.kind == "add" then
    return (self:input(id .. ".a") or 0) + (self:input(id .. ".b") or 0)
  end
end

-- what an input gets: the value of the output wired to it
function Board:input(pin)
  for _, wire in ipairs(self.wires) do
    if wire.to == pin then
      return self:valueOf(wire.from)
    end
  end
end

-- an input takes one wire: a wire dropped on it takes the place of the one it had
function Board:connect(from, to)
  for i = #self.wires, 1, -1 do
    if self.wires[i].to == to then
      table.remove(self.wires, i)
    end
  end

  self.wires[#self.wires + 1] = { from = from, to = to }
  self.panel:redraw()
end

-- a right click on a pin takes its wires away
function Board:unwire(pin)
  for i = #self.wires, 1, -1 do
    if self.wires[i].from == pin or self.wires[i].to == pin then
      table.remove(self.wires, i)
    end
  end

  self.panel:redraw()
end

-- a pin and its name in a row: an input's on the left, an output's on the right
function Board:pinRow(block, name, side)
  local id = block.id .. "." .. name
  local pin = ui.pin(id, {
    side = side,
    shape = side == "in" and "triangle" or "dot",
    tooltip = side == "in" and "Drop an output's wire here; a right click takes its wire away" or "Drag to an input to wire them",
    -- an output's pin drags its id, and an input takes it from an output of another block
    onDrag = side == "out" and function()
      return PIN, id
    end or nil,
    -- an input takes a pin's wire from another block; one from its own says why by the pointer
    onDragOver = side == "in" and function(dataType, value)
      if dataType ~= PIN then
        return false
      elseif value:match("^(.*)%.") == block.id then
        return false, "A block cannot wire into itself"
      end
      return true
    end or nil,
    onDrop = side == "in" and function(_, value)
      self:connect(value, id)
    end or nil,
    onMenu = function()
      self:unwire(id)
    end,
  })

  if side == "in" then
    return ui.row({ gap = 6, align = "center" }, { pin, ui.text(name) })
  end

  return ui.row({ gap = 6, align = "center" }, { ui.space({ grow = 1 }), ui.text(name), pin })
end

-- a block's rows: its inputs, a number's field, what a show gets, and its outputs
function Board:blockOf(block)
  local kind = KINDS[block.kind]
  local rows = {}

  for _, name in ipairs(kind.ins or {}) do
    rows[#rows + 1] = self:pinRow(block, name, "in")
  end

  if block.kind == "number" then
    rows[#rows + 1] = ui.number(block.value, { id = block.id .. ":value", width = 80, onSubmit = function(value)
      block.value = value
      self.panel:redraw()
    end })
  elseif block.kind == "add" then
    -- a dropdown on the board opens its choices at the board's zoom, and they close when the board moves
    rows[#rows + 1] = ui.dropdown(block.how or 1, HOWS, { id = block.id .. ":how", width = 80, onChange = function(index)
      block.how = index
      self.panel:redraw()
    end })
  elseif block.kind == "show" then
    local value = self:input(block.id .. ".value")
    -- in a row, so the text is as wide as it is, which the checks read
    rows[#rows + 1] = ui.row({}, { ui.text(value and tostring(value) or "nothing", { id = block.id .. ":shown" }) })
    -- the eye at the title's end hides the picture and shows it again
    rows[#rows + 1] = ui.button({ ui.icon(block.hidden and "eyeClosed" or "eye") }, { id = block.id .. ":eye", slot = "title",
      tooltip = block.hidden and "Show the picture" or "Hide the picture", onClick = function()
        block.hidden = not block.hidden
        self.panel:redraw()
      end })
    rows[#rows + 1] = not block.hidden and self:pictureOf(block, value) or nil
  end

  for _, name in ipairs(kind.outs or {}) do
    rows[#rows + 1] = self:pinRow(block, name, "out")
  end

  return ui.block({ id = block.id, x = block.x, y = block.y, title = kind.title, color = kind.color }, rows)
end

-- a show's picture of what it gets. draw.newImage makes an image of pixels in memory, and ui.image shows it as it shows an image file; when
-- the value changes, draw.setImagePixels gives the image new pixels, which ui draws at its next show, as it notices the image's new version.
-- With fill, it is as wide as the block, as its widest row, and as tall as its square shape gives
function Board:pictureOf(block, value)
  local grey = math.max(0, math.min(255, math.floor((value or 0) * 25.5 + 0.5)))

  if not block.picture then
    block.picture = draw.newImage(PICTURE_SIDE, PICTURE_SIDE, "")
  end

  if block.grey ~= grey then
    block.grey = grey
    -- each pixel is ARGB: opaque, and the same grey in red, green and blue
    local pixel = 0xFF000000 + grey * 0x10101

    for i = 0, PICTURE_SIDE * PICTURE_SIDE - 1 do
      picturePixels[i] = pixel
    end

    draw.setImagePixels(block.picture, picturePixels)
  end

  return ui.image(block.picture, { id = block.id .. ":picture", fill = true })
end

-- a new block of a kind at a place of the board; without a name, or with an empty one, it is named by its kind and number
function Board:add(kind, x, y, name)
  self.made = self.made + 1
  self.blocks[#self.blocks + 1] = { id = name ~= "" and name or (kind .. self.made), kind = kind, x = x, y = y, value = 0 }
  self.panel:redraw()
end

-- Delete takes the chosen blocks away, with their wires
function Board:remove()
  for i = #self.blocks, 1, -1 do
    local id = self.blocks[i].id

    if self.chosen[id] then
      table.remove(self.blocks, i)

      for w = #self.wires, 1, -1 do
        local wire = self.wires[w]

        if wire.from:match("^(.*)%.") == id or wire.to:match("^(.*)%.") == id then
          table.remove(self.wires, w)
        end
      end
    end
  end

  self.chosen = {}
  self.panel:redraw()
end

function Board:view(surface)
  self.scale = surface.scale
  local blocks, selected = {}, {}

  -- the frames are drawn behind the blocks, wherever they are in the list
  for _, frame in ipairs(self.frames) do
    blocks[#blocks + 1] = ui.frame({ id = frame.id, x = frame.x, y = frame.y, width = frame.width, height = frame.height, title = frame.title,
      color = frame.color })

    if self.chosen[frame.id] then
      selected[#selected + 1] = frame.id
    end
  end

  for _, block in ipairs(self.blocks) do
    blocks[#blocks + 1] = self:blockOf(block)

    if self.chosen[block.id] then
      selected[#selected + 1] = block.id
    end
  end

  return ui.column({ id = "root", grow = 1 }, {
    ui.row({ style = ui.styles().bar }, {
      ui.button("Fit", { id = "fit", tooltip = "Show every block", onClick = function()
        ui.fit(self.panel, "board", nil)
      end }),
      ui.text(("%d blocks, %d wires"):format(#self.blocks, #self.wires), { id = "count", color = "textDim" }),
    }),
    ui.board({
      id = "board",
      selected = selected,
      wires = self.wires,
      -- a press chooses one block, Ctrl or Shift adds one or takes it out, and a rectangle chooses those it touches
      onSelect = function(id, how, between)
        if how == "toggle" then
          self.chosen[id] = not self.chosen[id] or nil
        elseif how == "range" then
          self.chosen = {}

          for _, each in ipairs(between) do
            self.chosen[each] = true
          end
        else
          self.chosen = { [id] = true }
        end

        self.panel:redraw()
      end,
      -- a frame's move gives the blocks inside it too, and a drag of its corner its size
      onMove = function(places)
        for id, place in pairs(places) do
          local block = self:block(id) or self:frame(id)
          block.x, block.y = place.x, place.y
          block.width, block.height = place.width or block.width, place.height or block.height
        end

        self.moves = self.moves + 1
        self.panel:redraw()
      end,
      onOpen = function(id)
        self.opened = id
        self.panel:redraw()
      end,
      -- a right click beside the blocks adds a block where it was
      onMenu = function(x, y, block)
        if block then
          return
        end

        local boardX, boardY = ui.boardPoint(self.panel, "board", x, y)
        self.panel:openMenu({
          { label = "Add a number", onClick = function() self:add("number", boardX, boardY) end },
          { label = "Add an add", onClick = function() self:add("add", boardX, boardY) end },
          { label = "Add a show", onClick = function() self:add("show", boardX, boardY) end },
          -- a named entry makes a block named by what was typed into the menu's search, which is empty when nothing was (OpenECS DESIGN 6.8)
          { label = "Add a number named", named = true, onClick = function() self:add("number", boardX, boardY, ecs.menu.search()) end },
        })
      end,
    }, blocks),
  })
end

function Board:event(event)
  if event.type == "keyDown" and event.key == "Delete" then
    self:remove()
  end
end

-- the rectangles of the blocks and the pins, in the panel's pixels, and what the checks read
function Board:testState()
  local rects = {}

  for _, block in ipairs(self.blocks) do
    local ids = { block.id, block.id .. ":value", block.id .. ":shown", block.id .. ":picture", block.id .. ":how", block.id .. ":eye" }

    for _, name in ipairs(KINDS[block.kind].ins or {}) do
      ids[#ids + 1] = block.id .. "." .. name
    end

    for _, name in ipairs(KINDS[block.kind].outs or {}) do
      ids[#ids + 1] = block.id .. "." .. name
    end

    for _, id in ipairs(ids) do
      local rect = ui.rect(self.panel, id)

      if rect then
        rects[id] = { x = rect.x * self.scale, y = rect.y * self.scale, width = rect.width * self.scale, height = rect.height * self.scale }
      end
    end
  end

  for _, id in ipairs({ "board", "fit", "adding", "adding:title" }) do
    local rect = ui.rect(self.panel, id)
    rects[id] = rect and { x = rect.x * self.scale, y = rect.y * self.scale, width = rect.width * self.scale, height = rect.height * self.scale }
  end

  local places, chosen, shown = {}, {}, {}

  for _, block in ipairs(self.blocks) do
    places[block.id] = { x = block.x, y = block.y }

    if self.chosen[block.id] then
      chosen[#chosen + 1] = block.id
    end
  end

  for _, frame in ipairs(self.frames) do
    places[frame.id] = { x = frame.x, y = frame.y, width = frame.width, height = frame.height }

    if self.chosen[frame.id] then
      chosen[#chosen + 1] = frame.id
    end
  end

  table.sort(chosen)
  local wires = {}

  for i, wire in ipairs(self.wires) do
    wires[i] = wire.from .. ">" .. wire.to
  end

  table.sort(wires)
  return { rects = rects, places = places, chosen = chosen, wires = wires, moves = self.moves, opened = self.opened, shown = self:input("show.value"),
    note = ui.dropNote(self.panel) }
end

-- many blocks in a grid, wired in a chain, to measure the board with
local function fill(count)
  for _, made in pairs(Board.made or {}) do
    made.blocks, made.wires = {}, {}

    for i = 1, count do
      made.blocks[i] = { id = "n" .. i, kind = i % 2 == 1 and "number" or "add", x = ((i - 1) % 20) * 192, y = math.floor((i - 1) / 20) * 160, value = i }

      if i > 1 and i % 2 == 0 then
        made.wires[#made.wires + 1] = { from = "n" .. (i - 1) .. ".value", to = "n" .. i .. ".a" }
      end
    end

    made.panel:redraw()
  end
end

ecs.panel.registerType(ui.panelType({
  name = "panel",
  title = "Board",
  create = function(panel)
    local made = Board.create(panel)
    Board.made = Board.made or setmetatable({}, { __mode = "k" })
    Board.made[made] = made
    return made
  end,
  view = Board.view,
  event = Board.event,
  testState = Board.testState,
}))

-- a function that other plugins, keys and tests run by name, as board.fill
ecs.service.register({
  fill = { sig = "void(int count)", doc = "Put many blocks on every board, in a grid, wired in pairs, to measure it\n@param count How many", fn = fill },
})

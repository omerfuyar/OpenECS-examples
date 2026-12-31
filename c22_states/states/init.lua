-- A diagram of a door's states: each state is a box, a block of ui's board without a title, and each event an arrow from a box to another, or to the
-- same one. ui works out where the arrows go; the plugin keeps the boxes' places and the arrows, as a board's plugin does (c15_board).

local ecs = require("ecs")
local ui = require("ui")

---@class states.Diagram
---@field panel ecs.Panel
---@field states { name: string, x: number, y: number }[]
---@field events { id: string, from: string, to: string, name: string }[]
---@field chosen table<string, true>
---@field opened string?
---@field made integer
local Diagram = {}
Diagram.__index = Diagram

function Diagram.create(panel)
  return setmetatable({
    panel = panel,
    states = { { name = "closed", x = 80, y = 160 }, { name = "open", x = 400, y = 160 }, { name = "locked", x = 80, y = 352 } },
    events = {
      { id = "push", from = "closed", to = "open", name = "push" },
      { id = "pull", from = "open", to = "closed", name = "pull" },
      { id = "lock", from = "closed", to = "locked", name = "lock" },
      { id = "knock", from = "closed", to = "closed", name = "knock" },
    },
    chosen = {}, made = 0,
  }, Diagram)
end

-- a drag from a box's edge makes an arrow to the box where it ends, the same one for a loop, or to a new box when it ends beside them
function Diagram:connect(from, to, x, y)
  self.made = self.made + 1

  if to == nil then
    to = "state" .. self.made
    self.states[#self.states + 1] = { name = to, x = math.floor(x / 16 + 0.5) * 16, y = math.floor(y / 16 + 0.5) * 16 }
  end

  self.events[#self.events + 1] = { id = "event" .. self.made, from = from, to = to, name = "event" .. self.made }
  self.panel:redraw()
end

-- Delete takes the chosen boxes and arrows away, and the arrows of a box with it
function Diagram:remove()
  for i = #self.events, 1, -1 do
    local event = self.events[i]

    if self.chosen[event.id] or self.chosen[event.from] or self.chosen[event.to] then
      table.remove(self.events, i)
    end
  end

  for i = #self.states, 1, -1 do
    if self.chosen[self.states[i].name] then
      table.remove(self.states, i)
    end
  end

  self.chosen = {}
  self.panel:redraw()
end

function Diagram:view(surface)
  self.scale = surface.scale
  local boxes, arrows, selected = {}, {}, {}

  for _, state in ipairs(self.states) do
    -- a block without a title is its children alone
    boxes[#boxes + 1] = ui.block({ id = state.name, x = state.x, y = state.y, padding = 12 }, { ui.text(state.name) })
  end

  for i, event in ipairs(self.events) do
    arrows[i] = { id = event.id, from = event.from, to = event.to, label = event.name, tooltip = ("%s, from %s to %s"):format(event.name, event.from, event.to) }
  end

  for id in pairs(self.chosen) do
    selected[#selected + 1] = id
  end

  return ui.board({
    id = "board",
    selected = selected,
    arrows = arrows,
    onConnect = function(from, to, x, y)
      self:connect(from, to, x, y)
    end,
    -- a press chooses an arrow as it does a block; a rectangle chooses blocks only
    onSelect = function(id, how, between)
      if how == "toggle" then
        self.chosen[id] = not self.chosen[id] or nil
      else
        self.chosen = {}

        for _, each in ipairs(how == "range" and between or { id }) do
          self.chosen[each] = true
        end
      end

      self.panel:redraw()
    end,
    onMove = function(places)
      for _, state in ipairs(self.states) do
        local place = places[state.name]
        state.x, state.y = place and place.x or state.x, place and place.y or state.y
      end

      self.panel:redraw()
    end,
    onOpen = function(id)
      self.opened = id
    end,
  }, boxes)
end

function Diagram:event(event)
  if event.type == "keyDown" and event.key == "Delete" then
    self:remove()
  end
end

-- the rectangles of the boxes and the arrows' labels, in the panel's pixels, and what the checks read
function Diagram:testState()
  local rects, places, chosen, events = {}, {}, {}, {}

  local function save(id)
    local rect = ui.rect(self.panel, id)
    rects[id] = rect and { x = rect.x * self.scale, y = rect.y * self.scale, width = rect.width * self.scale, height = rect.height * self.scale }
  end

  save("board")

  for _, state in ipairs(self.states) do
    save(state.name)
    places[state.name] = { x = state.x, y = state.y }
  end

  for i, event in ipairs(self.events) do
    save(event.id)
    events[i] = ("%s: %s>%s"):format(event.name, event.from, event.to)
  end

  for id in pairs(self.chosen) do
    chosen[#chosen + 1] = id
  end

  table.sort(chosen)
  return { rects = rects, places = places, chosen = chosen, events = events, opened = self.opened }
end

ecs.panel.registerType(ui.panelType({
  name = "panel",
  title = "States",
  create = Diagram.create,
  view = Diagram.view,
  event = Diagram.event,
  testState = Diagram.testState,
}))

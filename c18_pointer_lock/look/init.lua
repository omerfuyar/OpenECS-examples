-- A view that the mouse turns, as in a game. A press, or F, locks the pointer to the panel: it hides, and the mouse turns the view by how far it moves, past the screen's edges too.
-- Then the panel alone gets the pointer's events: a press leaves a mark where the view looks, and the wheel zooms. Escape gives the pointer back.
-- The core gives it back too, whenever the user needs it elsewhere: for the core prefix, a menu, a dialog such as the one that Delete asks with, another panel or window, and a drag,
-- which a press with Shift starts, to carry where this view looks to another one.
-- W, A, S and D turn it too: the keys at their places on a US keyboard, so they lie together on every layout. It draws its own pointer, a ring, in place of the system's.

local ecs = require("ecs")
local draw = require("draw")

local TURN = 0.2 -- how many degrees the view turns for each pixel that the mouse moves
local NARROW, WIDE = 20, 120 -- the least and the most degrees that the view shows across
local STEEP = 80 -- how many degrees the view looks up and down at most
local STEP = 10 -- how many degrees a key turns it
local KEYS = { W = { 0, STEP }, A = { -STEP, 0 }, S = { 0, -STEP }, D = { STEP, 0 } } -- how far the key at each place turns it: right, and up
local NAMES = { [0] = "N", [90] = "E", [180] = "S", [270] = "W" }

local views = {} -- every open view, by its panel

-- each panel's state is an object of View, whose functions are methods
local View = {}
View.__index = View

function View.create(panel)
  panel:acceptDrops({ "look.direction" })
  panel.cursor = "none"
  -- heading is in degrees right of north, pitch in degrees up, and field how many degrees the view shows across
  local view = setmetatable({ panel = panel, heading = 0, pitch = 0, field = 90, marks = {}, locked = false, unlocks = 0, leaves = 0 }, View)
  views[panel] = view
  return view
end

function View:destroy()
  views[self.panel] = nil
end

-- locks the pointer, which fails while the user needs it elsewhere, such as for a divider that they drag
function View:lookAround()
  local locked, why = self.panel:lockPointer()
  self.locked, self.why = locked == true, why

  if not locked then
    ecs.log.warn("Cannot look around: " .. why)
  end

  self.panel:redraw()
end

-- where a direction is in the view, in layout units
function View:place(heading, pitch)
  local perDegree = self.width / self.field
  local right = (heading - self.heading + 180) % 360 - 180
  return self.width / 2 + right * perDegree, self.height / 2 + (self.pitch - pitch) * perDegree
end

function View:draw(surface)
  self.width, self.height = surface.width / surface.scale, surface.height / surface.scale
  local font = draw.font("ui")
  local _, horizon = self:place(0, 0)
  draw.fill(surface, 0, 0, self.width, self.height, "#24344D")
  draw.fill(surface, 0, horizon, self.width, self.height, "#2C3A2C")

  -- a line for every 15 degrees along the horizon
  for heading = 0, 345, 15 do
    local x = self:place(heading, 0)
    draw.fill(surface, x, horizon - 8, 1, 16, "#ECEFF4")
    draw.text(surface, font, NAMES[heading] or tostring(heading), x + 4, horizon - 24, 13, "#ECEFF4")
  end

  for _, mark in ipairs(self.marks) do
    local x, y = self:place(mark.heading, mark.pitch)
    draw.fill(surface, x - 4, y - 4, 8, 8, "accent")
  end

  -- the middle, where a press leaves a mark
  draw.fill(surface, self.width / 2 - 8, self.height / 2, 17, 1, "#ECEFF4")
  draw.fill(surface, self.width / 2, self.height / 2 - 8, 1, 17, "#ECEFF4")
  draw.text(surface, font, self.locked and "Escape gives the pointer back" or "Press to look around", 12, self.height - 28, 13, "#ECEFF4")

  -- its own pointer, gone while it is locked, as the system's is
  if self.over and not self.locked then
    draw.roundedOutline(surface, self.x / surface.scale - 6, self.y / surface.scale - 6, 12, 12, 6, 2, "#ECEFF4")
  end
end

-- turns the view by some degrees to the right and up
function View:turn(right, up)
  self.heading = (self.heading + right) % 360
  self.pitch = math.max(-STEEP, math.min(STEEP, self.pitch + up))
end

function View:event(event)
  if event.type == "pointerDown" and event.shift then
    self.panel:startDrag("look.direction", { heading = self.heading, pitch = self.pitch })
  elseif event.type == "pointerDown" and not self.locked then
    self:lookAround()
  elseif event.type == "pointerDown" then
    self.marks[#self.marks + 1] = { heading = self.heading, pitch = self.pitch }
  elseif event.type == "pointerMove" and self.locked then
    self:turn(event.moveX * TURN, -event.moveY * TURN)
  elseif event.type == "wheel" and self.locked then
    self.field = math.max(NARROW, math.min(WIDE, self.field - event.scrollY * 5))
  elseif event.type == "keyDown" and event.key == "Escape" then
    self.panel:unlockPointer()
  elseif event.type == "keyDown" and event.key == "Delete" and #self.marks > 0 then
    if ecs.dialog.showMessage("Look around", "Remove the marks of this view?", { "Remove", "Cancel" }) == 1 then
      self.marks = {}
    end
  elseif event.type == "keyDown" and KEYS[event.place] then
    self:turn(KEYS[event.place][1], KEYS[event.place][2])
  elseif event.type == "drop" then
    self.heading, self.pitch = event.value.heading, event.value.pitch
  elseif event.type == "pointerUnlocked" then
    -- whatever ended the lock, unlockPointer too, so this is the only place that forgets it
    self.locked = false
    self.unlocks += 1
  elseif event.type == "pointerLeave" then
    self.leaves += 1
  end

  self.over = event.type ~= "pointerLeave" and (self.over or event.type == "pointerMove")

  -- the place of the last event that has one, which stays while the pointer is locked
  self.x, self.y = event.x or self.x, event.y or self.y
  self.panel:redraw()
end

-- what a test reads of the panel
function View:testState()
  return { locked = self.locked, why = self.why, heading = self.heading, pitch = self.pitch, field = self.field, marks = #self.marks, unlocks = self.unlocks, leaves = self.leaves, x = self.x, y = self.y, cursor = self.panel.cursor }
end

ecs.panel.registerType({
  name = "view",
  title = "Look around",
  create = View.create,
  destroy = View.destroy,
  draw = View.draw,
  event = View.event,
  testState = View.testState,
})

-- a key and the panel's menu run it for the focused panel, which may lock the pointer
ecs.service.register({
  around = {
    sig = "void(handle<ecs.panel>)",
    doc = "Look around",
    fn = function(panel)
      if views[panel] then
        views[panel]:lookAround()
      end
    end,
  },
})
ecs.key.bind("look.view", "F", "look.around")
ecs.menu.add("look.view", { "look.around" })

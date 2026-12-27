-- A number that keys step up and down.

local ecs = require("ecs")

local draw = require("draw") -- the functions of a plugin the manifest depends on

local steppers = {} -- every open stepper, by its panel

local function step(panel, amount)
  local stepper = steppers[panel]

  if stepper then
    stepper.value += amount
    panel.title = ("Stepper (%d)"):format(stepper.value)
    panel:redraw()
  end
end

-- each panel's state is an object of Stepper, whose functions are methods
local Stepper = {}
Stepper.__index = Stepper

function Stepper.create(panel)
  local stepper = setmetatable({ panel = panel, value = 0 }, Stepper)
  steppers[panel] = stepper
  return stepper
end

function Stepper:destroy()
  steppers[self.panel] = nil
end

function Stepper:draw(surface)
  -- a text names a function in braces, and ecs.key.text gives it the key that runs the function now, as the user's keyboard labels it: the
  -- preset and the user may move each key. When a key changes, the core draws every panel again
  self.hint = ecs.key.text("{stepper.back} sets it back")
  surface:fill(0, 0, surface.width, surface.height, "panel")
  draw.text(surface, draw.font("ui"), tostring(self.value), 24, 24, 48, "text")
  draw.text(surface, draw.font("ui"), self.hint, 24, 88, 13, "textDim")
  draw.text(surface, draw.font("ui"), self.asks and "Press a key" or self.answer or "", 24, 112, 13, "text")
end

-- what a test reads of the panel: its hint, the last key that came to it, and what it says of the key that it asked for
function Stepper:testState()
  return { hint = self.hint, key = self.key, asks = self.asks, answer = self.answer }
end

-- a key press as a key combination, such as "Ctrl+9"
local function combination(event)
  return (event.ctrl and "Ctrl+" or "") .. (event.shift and "Shift+" or "") .. (event.alt and "Alt+" or "") .. (event.super and "Super+" or "") .. event.key
end

-- keys that no binding takes come to the focused panel, and so does the key press that it asked for with takeNextKey, whatever the key runs
function Stepper:event(event)
  if event.type == "unfocused" then
    self.asks = false -- the core gives no key to a panel that lost the focus since it asked
    self.panel:redraw()
  end

  if event.type ~= "keyDown" then
    return
  end

  self.key = combination(event)

  if self.asks then
    -- ecs.key.uses gives the bindings that a press of the key runs now where the panel's keys work, and none for a key that runs nothing
    local runs = {}

    for i, binding in ipairs(ecs.key.uses("stepper.panel", self.key)) do
      runs[i] = binding["function"]
    end

    self.asks = false
    self.answer = ("%s runs %s"):format(ecs.key.label(self.key), runs[1] and table.concat(runs, " and ") or "nothing")
    self.panel:redraw()
  elseif event.key == "Space" then
    step(self.panel, 10)
  end
end

ecs.panel.registerType({
  name = "panel",
  title = "Stepper",

  create = Stepper.create,

  destroy = Stepper.destroy,

  draw = Stepper.draw,

  event = Stepper.event,

  testState = Stepper.testState,
})

-- a handle stands for an object of the core or a plugin, here a panel
-- a function that keys run on a panel takes it as handle<ecs.panel>; the key passes the focused panel
ecs.service.register({
  up = { sig = "void(handle<ecs.panel>)", doc = "Step up", fn = function(panel) step(panel, 1) end },
  down = { sig = "void(handle<ecs.panel>)", doc = "Step down", fn = function(panel) step(panel, -1) end },
  back = { sig = "void(handle<ecs.panel>)", doc = "Set back to 0", fn = function(panel) step(panel, steppers[panel] and -steppers[panel].value or 0) end },
  ask = {
    sig = "void(handle<ecs.panel>)",
    doc = "Say what the next key runs",
    fn = function(panel)
      if steppers[panel] then
        steppers[panel].asks = true
        panel:takeNextKey(true)
        panel:redraw()
      end
    end,
  },
  resetAll = {
    sig = "void()",
    doc = "Set every stepper to 0",
    fn = function()
      for panel, stepper in pairs(steppers) do
        step(panel, -stepper.value)
      end
    end,
  },
})

-- bind gives a function a default key, working while a panel of the plugin's type has focus; the function must exist first
-- the preset's keys and the user's settings win over these defaults, as preset.lua shows
ecs.key.bind("stepper.panel", "Up", "stepper.up")
ecs.key.bind("stepper.panel", "Down", "stepper.down")
-- not every keyboard types / by itself: there, it is the key at the place of a US keyboard's /
ecs.key.bind("stepper.panel", "Ctrl+/", "stepper.back")

-- the next key press after F1 goes to the panel alone, so it says what the key runs in place of running it
ecs.key.bind("stepper.panel", "F1", "stepper.ask")

-- nil as the scope binds a key for the whole tool, which works whichever panel has the focus; the plugin's panel types' keys win over it
ecs.key.bind(nil, "Ctrl+9", "stepper.resetAll")
-- the rival plugin binds these too: both are errors, and neither runs, until the preset binds Ctrl+Q
ecs.key.bind(nil, "Ctrl+R", "stepper.resetAll")
ecs.key.bind(nil, "Ctrl+Q", "stepper.resetAll")

-- the panel's menu (a right click on its tab) shows these functions with their keys, after the core's entries; the menu of a panel type is
-- its name, and the items of one group stand together
ecs.menu.add("stepper.panel", { "stepper.up", group = "step", order = 1 })
ecs.menu.add("stepper.panel", { "stepper.down", group = "step", order = 2 })
ecs.menu.add("stepper.panel", { "stepper.back", group = "step", order = 3 })

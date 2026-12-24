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

-- the key that sets the panel's number back, a character that not every keyboard types by itself: there it is the key at the place of a US
-- keyboard's /, and ecs.key.label gives the key as the user's keyboard labels it, to show it
local BACK_KEY = "Ctrl+/"

function Stepper:draw(surface)
  self.hint = ecs.key.label(BACK_KEY) .. " sets it back"
  surface:fill(0, 0, surface.width, surface.height, "panel")
  draw.text(surface, draw.font("ui"), tostring(self.value), 24, 24, 48, "text")
  draw.text(surface, draw.font("ui"), self.hint, 24, 88, 13, "textDim")
end

-- what a test reads of the panel
function Stepper:testState()
  return { hint = self.hint }
end

-- keys that no binding takes come to the focused panel
function Stepper:event(event)
  if event.type == "keyDown" and event.key == "Space" then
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
ecs.key.bind("stepper.panel", BACK_KEY, "stepper.back")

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

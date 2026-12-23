-- A greeting whose name, colour and size are settings. The settings window (Alt+W, then ",") shows and changes them.

local ecs = require("ecs")
local draw = require("draw")

local COLORS = { blue = "#5E81AC", green = "#A3BE8C", red = "#BF616A" }

-- the greeting's least and greatest size, and what a step changes it by
local SIZE = { min = 8, max = 96, step = 2 }

local greetings = {} -- every open greeting, by its panel

local function title()
  return ("Hello, %s (%d)"):format(ecs.setting.get("greeter.name"), ecs.setting.get("greeter.size"))
end

-- runs after a setting's value in effect changes, whichever layer changed it
local function changed()
  for _, greeting in pairs(greetings) do
    greeting.panel.title = title()
    greeting.panel:redraw()
  end
end

-- a setting has a type, and the core takes only values of that type: bool, integer, number, string, choice, key, color, path, list or table
-- its value in effect comes from the highest of three layers: the default declared here, then the preset, then the user's settings file
-- declare settings while the plugin loads; a setting's name starts with the plugin's name
ecs.setting.declare({ name = "name", type = "string", description = "Who to greet", default = "world", changed = changed })
ecs.setting.declare({ name = "color", type = "choice", description = "Colour of the greeting", default = "green", choices = { "blue", "green", "red" }, changed = changed })
-- min and max limit an integer or a number, so no value in a file, and no slip in the settings window, makes the greeting unreadable; step is what the
-- window changes it by. Any of the three may be left out
ecs.setting.declare({
  name = "size", type = "integer", description = "Size of the greeting; the wheel changes it", default = 32,
  min = SIZE.min, max = SIZE.max, step = SIZE.step, changed = changed,
})
ecs.setting.declare({ name = "background", type = "color", description = "Colour behind the greeting", default = "#2E3440", changed = changed })
ecs.setting.declare({ name = "folder", type = "folder", description = "Folder of greetings", default = "/tmp/greetings" })
ecs.setting.declare({ name = "secret", type = "bool", description = "Hidden setting", default = false, hidden = true })

-- the core tells every plugin when any setting changes, its own or another's, such as the core's font, which the greeting is drawn in
local heard = {} -- how many times each setting changed, by its full name

ecs.event.subscribe("ecs.settingChanged", function(_, value)
  heard[value.name] = (heard[value.name] or 0) + 1

  if value.name == "ecs.font" then
    changed()
  end
end)

-- a value that a setting does not take, such as a colour that is not a choice or a size above its max, is ignored, and the core says so once, in a
-- warning of the log, which the core emits as ecs.logged
local ignored = 0

ecs.event.subscribe("ecs.logged", function(_, line)
  if line.plugin == "ecs" and line.level == "warn" and line.message:find("Setting 'greeter.", 1, true) then
    ignored += 1
  end
end)

-- each panel's state is an object of Greeter, whose functions are methods
local Greeter = {}
Greeter.__index = Greeter

function Greeter.create(panel)
  local greeting = setmetatable({ panel = panel }, Greeter)
  greetings[panel] = greeting
  panel.title = title()
  return greeting
end

function Greeter:destroy()
  greetings[self.panel] = nil
end

-- the settings that changed, and the warnings about values ignored, are part of the panel's state, so the test can see them
function Greeter:saveState()
  local folderInfo = ecs.setting.explain("greeter.folder")
  local secretInfo = ecs.setting.explain("greeter.secret")
  local sizeInfo = ecs.setting.explain("greeter.size")
  return {
    heard = heard,
    ignored = ignored > 0 and ignored or nil,
    folderType = folderInfo and folderInfo.type,
    folderHidden = folderInfo and folderInfo.hidden,
    secretHidden = secretInfo and secretInfo.hidden,
    sizeLimits = sizeInfo and { sizeInfo.min, sizeInfo.max, sizeInfo.step },
  }
end

-- get gives the value in effect
function Greeter:draw(surface)
  surface:fill(0, 0, surface.width, surface.height, ecs.setting.get("greeter.background"))
  draw.text(surface, draw.font("ui"), "Hello, " .. ecs.setting.get("greeter.name") .. "!", 24, 24, ecs.setting.get("greeter.size"), COLORS[ecs.setting.get("greeter.color")])
end

function Greeter:event(event)
  if event.type == "wheel" and event.scrollY ~= 0 then
    -- a wheel across, as Shift gives, changes nothing; set writes the value into the user's settings file, the highest layer; changed runs afterwards, not during this call
    -- set refuses a size outside the setting's limits, so the wheel stops at them
    local size = ecs.setting.get("greeter.size") + (event.scrollY > 0 and SIZE.step or -SIZE.step)
    ecs.setting.set("greeter.size", math.max(SIZE.min, math.min(SIZE.max, size)))
  elseif event.type == "pointerDown" and event.button == 3 then
    -- set with nil takes the user's value away, so the value below it applies again: the preset's, a theme's or the default
    ecs.setting.set("greeter.size", nil)
  elseif event.type == "pointerDown" then
    -- explain tells which layer a value comes from: "default", "preset" or "user"
    local explanation = assert(ecs.setting.explain("greeter.name"))
    ecs.log.info(("greeter.name is '%s', from the %s layer."):format(explanation.value, explanation.layer))
  end
end

ecs.panel.registerType({
  name = "panel",
  title = "Greeting",

  create = Greeter.create,

  destroy = Greeter.destroy,

  saveState = Greeter.saveState,

  draw = Greeter.draw,

  event = Greeter.event,
})

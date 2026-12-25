-- A component: a plain function that gives ui's elements, which a panel shows as often as it likes. Here a counter, a section with a number
-- and a button, is shown twice. ui.scope keeps the ids of its elements apart, so both have an "add" button; ui.state keeps each counter's
-- number in the panel, so the component needs no table of its own in the panel's state; and ui.redraw draws the panel again from a callback,
-- so the component needs no panel passed to it.

local ecs = require("ecs")
local ui = require("ui")

-- how many times each counter's body was built, and the counters whose state ui dropped, for the test
local built, unmounted = {}, {}

-- a counter: a section whose body is a function, which ui calls only while the section is open, so a closed counter builds nothing
local function counter(name)
  return ui.scope(name, function()
    -- the counter's state is the same table at each draw; it goes when a draw no longer shows the counter, and persist saves it with the panel
    local count = ui.state("count", { value = 0 }, {
      persist = true,
      onUnmount = function()
        unmounted[#unmounted + 1] = name
      end,
    })

    return ui.section(name, { id = "card" }, function()
      built[name] = (built[name] or 0) + 1
      return {
        ui.text("Count: " .. count.value, { id = "count" }),
        ui.button("Add", {
          id = "add",
          onClick = function()
            count.value = count.value + 1
            ui.redraw()
          end,
        }),
      }
    end)
  end)
end

local Components = {}
Components.__index = Components

function Components.create(panel)
  -- files dropped from another application arrive as file-list, which the panel accepts
  panel:acceptDrops({ "file-list" })
  return setmetatable({ panel = panel, second = true, locked = false, file = "", before = 0, rects = {}, scale = 1 }, Components)
end

function Components:view(surface)
  self.scale = surface.scale
  return ui.column({ style = ui.styles().view, grow = 1 }, {
    ui.toggle(self.second, { id = "second", label = "Show the second counter", onChange = function(on) self.second = on end }),
    ui.toggle(self.locked, { id = "locked", label = "Lock the counters", onChange = function(on) self.locked = on end }),
    -- disabled passes down to every element inside, so the counters' buttons are locked too, even those that a section builds later
    ui.column({ id = "counters", disabled = self.locked, gap = 8 }, {
      counter("first"),
      self.second and counter("second"),
    }),
    -- a property takes a drop anywhere on its row; onDragOver says whether one may land: one file only. A control of the component's own
    -- that sets fills grows in the property as a field does
    ui.property("File", {
      id = "file",
      onDragOver = function(_, value)
        return #value <= 1
      end,
      onDrop = function(_, value)
        self.file = value[1] or ""
      end,
    }, {
      ui.row({ id = "shown", fills = true, border = "frame", padding = 4 }, { ui.text(self.file ~= "" and self.file or "Drop a file") }),
    }),
    ui.property("Plain", {}, { ui.row({ id = "plain", border = "frame", padding = 4 }, { ui.text("Kept") }) }),
    -- a label too long for its part goes on to a second line, and no further: the last is cut there with an ellipsis
    ui.column({ width = 240, gap = 4 }, {
      ui.property("Speed", { id = "short" }, { ui.text("1") }),
      ui.property("Radial acceleration", { id = "long" }, { ui.text("2") }),
      ui.property("Radial acceleration of every particle at its birth", { id = "longer" }, { ui.text("3") }),
    }),
  })
end

-- after each show the layout is known, so the panel keeps the rectangles that the test reads
local IDS = { "second", "locked", "first.card:heading", "first.add", "first.count", "second.card:heading", "second.add", "file", "shown", "plain",
  "short", "long", "longer" }

function Components:afterShow()
  self.rects = {}

  for _, id in ipairs(IDS) do
    local rect = ui.rect(self.panel, id)

    if rect then
      self.rects[id] = { x = rect.x * self.scale, y = rect.y * self.scale, width = rect.width * self.scale, height = rect.height * self.scale }
    end
  end
end

-- each event comes here before ui: F2 is taken, so ui never sees it
function Components:beforeEvent(event)
  if event.type == "keyDown" and event.key == "F2" then
    self.before = self.before + 1
    return true
  end
end

function Components:testState()
  return { rects = self.rects, built = built, unmounted = unmounted, file = self.file, before = self.before }
end

ecs.panel.registerType(ui.panelType({
  name = "panel",
  title = "Components",
  create = Components.create,
  view = Components.view,
  afterShow = Components.afterShow,
  beforeEvent = Components.beforeEvent,
  testState = Components.testState,
}))

-- a panel type of the plugin's own, whose functions call ui.show and ui.event as ui.panelType's do. Its destroy should call ui.forget too: it has
-- none, so the test sees that a panel that ui still knows after it closed harms nothing
ecs.panel.registerType({
  name = "careless",
  title = "Careless",
  create = function(panel)
    return { panel = panel, file = "" }
  end,
  draw = function(self, surface)
    ui.show(self.panel, surface, ui.path(self.file, {
      id = "file",
      onSubmit = function(path)
        self.file = path
        self.panel:redraw()
      end,
    }))
  end,
  event = function(self, event)
    ui.event(self.panel, event)
  end,
  testState = function(self)
    return { file = self.file, browse = ui.rect(self.panel, "file:browse") }
  end,
})

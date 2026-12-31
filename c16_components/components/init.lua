-- A component: a plain function that gives ui's elements, which a panel shows as often as it likes. Here a counter, a section with a number
-- and a button, is shown three times. ui.scope keeps the ids of its elements apart, so both have an "add" button; ui.state keeps each counter's
-- number in the panel, so the component needs no table of its own in the panel's state; and ui.redraw draws the panel again from a callback,
-- so the component needs no panel passed to it.

local ecs = require("ecs")
local ui = require("ui")

-- how many times each counter's body was built, and the counters whose state ui dropped, for the test
local built, unmounted = {}, {}

-- a counter: a section whose body is a function, which ui calls only while the section is open, so a closed counter builds nothing. With move,
-- a drag of its heading puts it before or after another counter: onDrag gives what the heading drags, and dropBeside makes ui say on which
-- side of the section it was dropped, and mark that side while the drag is over it
local function counter(name, move)
  return ui.scope(name, function()
    -- the counter's state is the same table at each draw; it goes when a draw no longer shows the counter, but folding a section around it only
    -- hides it; persist saves it with the panel
    local count = ui.state("count", { value = 0 }, {
      persist = true,
      onUnmount = function()
        unmounted[#unmounted + 1] = name
      end,
    })

    return ui.section(name, {
      id = "card",
      onDrag = move and function() return "components.counter", name end,
      dropBeside = true,
      onDragOver = function(dataType) return dataType == "components.counter" end,
      onDrop = move and function(_, dragged, _, _, where) move(dragged, name, where) end,
    }, function()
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

local NAMES = {}

for i = 1, 100 do
  NAMES[i] = { id = "name" .. i, label = "Name " .. i }
end

-- a component that holds a tree, which ui builds the rows in view of: it finds them in the scope and in the section's body that the tree is made in
local function names()
  return ui.scope("names", function()
    return ui.section("Names", { id = "card" }, function()
      return { ui.tree(NAMES, { id = "tree", height = 60 }) }
    end)
  end)
end

local Components = {}
Components.__index = Components

function Components.create(panel)
  -- files dropped from another application arrive as file-list, which the panel accepts
  panel:acceptDrops({ "file-list", "components.counter" })
  return setmetatable({ panel = panel, order = { "first", "second" }, others = true, locked = false, file = "", before = 0, rects = {}, scale = 1 }, Components)
end

-- puts a counter before or after another one
function Components:move(name, other, where)
  local order = {}

  for _, each in ipairs(self.order) do
    if each == other and where == "before" and name ~= other then
      order[#order + 1] = name
    end

    if each ~= name or name == other then
      order[#order + 1] = each
    end

    if each == other and where == "after" and name ~= other then
      order[#order + 1] = name
    end
  end

  self.order = order
  ui.redraw()
end

function Components:view(surface)
  self.scale = surface.scale
  local counters = {}

  for _, name in ipairs(self.order) do
    counters[#counters + 1] = (name == "first" or self.others) and counter(name, function(...) self:move(...) end) or false
  end
  return ui.column({
    style = ui.styles().view,
    grow = 1,
    -- a file dropped anywhere: the counters' sections let it pass to the element around, as it is not their kind
    onDragOver = function(dataType) return dataType == "file-list" end,
    onDrop = function(_, value) self.file = value[1] or "" end,
  }, {
    ui.toggle(self.others, { id = "others", label = "Show the other counters", onChange = function(on) self.others = on end }),
    ui.toggle(self.locked, { id = "locked", label = "Lock the counters", onChange = function(on) self.locked = on end }),
    -- disabled passes down to every element inside, so the counters' buttons are locked too, even those that a section builds later
    ui.column({ id = "counters", disabled = self.locked, gap = 8 }, {
      counters[1],
      counters[2],
      -- the bodies of these sections are not built while one is closed, and the counter goes on from its number when both are open again
      self.others and ui.section("More", { id = "more" }, function()
        return {
          ui.section("Deeper", { id = "deeper" }, function()
            return { counter("third") }
          end),
        }
      end),
    }),
    -- a property takes a drop anywhere on its row; onDragOver says whether one may land: one file only, and says why, so it does not pass to the
    -- column around. A control of the component's own
    -- that sets fills grows in the property as a field does
    ui.property("File", {
      id = "file",
      onDragOver = function(dataType, value)
        if dataType ~= "file-list" then
          return false
        end
        return #value <= 1, #value > 1 and "One file only" or nil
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
    names(),
  })
end

-- after each show the layout is known, so the panel keeps the rectangles that the test reads
local IDS = { "others", "locked", "first.card:heading", "first.add", "first.count", "second.card:heading", "second.add", "more:heading",
  "deeper:heading", "third.add", "file", "shown", "plain", "short", "long", "longer" }

-- the elements that only this plugin shows, not the C one
local OWN_IDS = { "names.tree", "names.tree:name1", "names.tree:name100" }

function Components:afterShow()
  local function rects(ids)
    local found = {}

    for _, id in ipairs(ids) do
      local rect = ui.rect(self.panel, id)
      found[id] = rect and { x = rect.x * self.scale, y = rect.y * self.scale, width = rect.width * self.scale, height = rect.height * self.scale }
    end

    return found
  end

  self.rects, self.ownRects = rects(IDS), rects(OWN_IDS)
end

-- each event comes here before ui: F2 is taken, so ui never sees it
function Components:beforeEvent(event)
  if event.type == "keyDown" and event.key == "F2" then
    self.before = self.before + 1
    return true
  end
end

function Components:testState()
  return { rects = self.rects, ownRects = self.ownRects, built = built, unmounted = unmounted, file = self.file, before = self.before }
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

-- a component whose controls open something of their own: a dropdown's choices, a menu of choices in folders, the colour picker and a curve's
-- menu. What the user takes there comes later than the panel's event, and yet each callback runs as one of the panel's, so ui.redraw draws it
local function look(state, name)
  return ui.scope(name, function()
    local function set(key)
      return function(value)
        state[key] = value
        state.hosts[key] = ui.panel()
        ui.redraw()
      end
    end

    return ui.column({ gap = 8 }, {
      ui.dropdown(state.size, { "Small", "Large" }, { id = "size", onChange = set("size") }),
      ui.dropdown(state.kind, { "Metal/Gold", "Metal/Iron", "Wood" }, { id = "kind", folders = "/", onChange = set("kind") }),
      ui.color(state.tint, { id = "tint", alpha = true, onChange = set("tint") }),
      ui.curve(state.fade, { id = "fade", height = 60, onSubmit = set("fade") }),
      ui.text(("%d, %d, %s, %d points"):format(state.size, state.kind, state.tint, #state.fade), { id = "shown" }),
    })
  end)
end

local function newLook()
  return { size = 1, kind = 3, tint = "#336699FF", fade = { { x = 0, y = 0 }, { x = 0.5, y = 0.5 }, { x = 1, y = 1 } }, hosts = {} }
end

local Looks = {}
Looks.__index = Looks

function Looks.create(panel)
  return setmetatable({ panel = panel, look = newLook(), inPopup = newLook(), scale = 1 }, Looks)
end

-- the same component in the panel and in a popup, which is the host of what is in it
function Looks:view(surface)
  self.scale = surface.scale
  return ui.column({ style = ui.styles().view, grow = 1 }, {
    look(self.look, "panel"),
    ui.button("In a popup", { id = "open", onClick = function()
      local rect = ui.rect(self.panel, "open")
      self.popup = ui.popup(self.panel, {
        anchor = { x = rect.x * self.scale, y = rect.y * self.scale, height = rect.height * self.scale },
        width = 320,
        height = 260,
        view = function()
          return ui.column({ padding = 8, grow = 1 }, { look(self.inPopup, "popup") })
        end,
        closed = function()
          self.popup = nil
        end,
      })
    end }),
  })
end

-- what the callbacks gave, whose host each found, and where the elements are, in pixels of the panel or the popup
function Looks:testState()
  local function rects(host, name)
    local found = {}

    for _, id in ipairs({ "size", "kind", "tint", "fade" }) do
      local rect = host and ui.rect(host, name .. "." .. id)
      found[id] = rect and { x = rect.x * self.scale, y = rect.y * self.scale, width = rect.width * self.scale, height = rect.height * self.scale }
    end

    return found
  end

  local function taken(state, host)
    local own = {}

    for key, found in pairs(state.hosts) do
      own[key] = found == host
    end

    return { size = state.size, kind = state.kind, tint = state.tint, points = #state.fade, own = own }
  end

  local open = ui.rect(self.panel, "open")
  return { panel = taken(self.look, self.panel), popup = taken(self.inPopup, self.popup), rects = rects(self.panel, "panel"),
    inPopup = rects(self.popup, "popup"), open = open and { x = open.x * self.scale, y = open.y * self.scale } }
end

ecs.panel.registerType(ui.panelType({
  name = "looks",
  title = "Looks",
  create = Looks.create,
  view = Looks.view,
  testState = Looks.testState,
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

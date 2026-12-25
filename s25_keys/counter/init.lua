-- A counter whose function has keys and a menu entry, for the keys standard plugin to list: the key list shows each function that keys can
-- run, and changes, removes and adds its keys in the user's settings.

local ecs = require("ecs")

local ui = require("ui")

local count = 0
local whyNot, keys, ended = {}, {}, nil

-- the functions that the keys after the prefix run, each with why it cannot now, or "", and its key, and the key that ended the prefix and ran
-- nothing, for the test
ecs.event.subscribe("ecs.prefix", function(_, value)
  if value.waiting then
    whyNot, keys, ended = {}, {}, nil

    for _, item in ipairs(value.keys) do
      whyNot[item["function"]], keys[item["function"]] = item.why or "", item.key
    end
  else
    ended = value.key and { key = value.key, why = value.why }
  end
end)

-- the plugin's own event: each panel of its type draws again when it comes
ecs.event.declare("counted", "The count went up: the new count")

local function countMore()
  count += 1
  ecs.event.emit("counter.counted", count)
end

-- a function that takes no arguments, or the focused panel, can be bound to a key; the key list lists it with its description
ecs.service.register({
  count = { sig = "void()", doc = "Count one more", fn = countMore },
})

-- a plugin gives its own functions a key after the core prefix, Alt+W, then C
ecs.key.bind("prefix", "C", "counter.count")

-- and a key for the whole tool, which ui binds too, to search in a panel: two plugins that bind one key for the whole tool are an error,
-- and neither runs, until the user chooses one in the key list, which shows both, or the preset binds the key
ecs.key.bind(nil, "Ctrl+F", "counter.count")

-- its item in the menu Counter, which the preset names among the title bar's menus
ecs.menu.add("Counter", { "counter.count" })

-- each panel's state is an object of Counter, whose functions are methods
local Counter = {}
Counter.__index = Counter

function Counter.create(panel)
  return setmetatable({ panel = panel }, Counter)
end

function Counter:saveState()
  return { count = count }
end

function Counter:testState()
  -- the layer of each key that runs in the whole tool: "user" is the user's settings file for every tool, and "tool" the one for this tool
  local layers = {}

  for _, binding in ipairs(ecs.key.list()) do
    if binding.active and not binding.scope then
      layers[binding.key] = binding.layer
    end
  end

  return { whyNot = whyNot, keys = keys, ended = ended, layers = layers, rects = { count = ui.rect(self.panel, "count") } }
end

function Counter:view()
  return ui.column({ padding = 12, gap = 8, align = "start" }, {
    ui.text(("Counted %d times"):format(count), { textScale = 1.5 }),
    -- the function in braces is the key that runs it now, which the button's tooltip shows, whatever the user made of the keys
    ui.button("Count", { id = "count", tooltip = "Count one more", keys = "{counter.count}", onClick = countMore }),
  })
end

ecs.panel.registerType(ui.panelType({
  name = "panel",
  title = "Counter",
  redrawOn = { "counter.counted" },
  create = Counter.create,
  saveState = Counter.saveState,
  testState = Counter.testState,
  view = Counter.view,
}))

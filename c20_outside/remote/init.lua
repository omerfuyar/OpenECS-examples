-- Stands for what lets something outside use a tool, such as a server that another program talks to. It knows the tool's functions only from
-- ecs.service.listOffered, so it works with any tool, and needs no dependency on their plugins. Here it shows them as forms, made from what each takes.

local ecs = require("ecs")
local ui = require("ui")

-- ui's own styles, which its standard views use too
local STYLES = ui.styles()

local NUMBERS = { int = 0, int64 = 0, float = 2, double = 2 } -- the types that a number field edits, with its digits after the point

-- writes what a call gave as a text: a table as its fields, sorted by their names after its list
local function write(value)
  if type(value) ~= "table" then
    return tostring(value)
  end

  local parts, names = {}, {}

  for i, item in ipairs(value) do
    parts[i] = write(item)
  end

  for name in pairs(value) do
    names[#names + 1] = type(name) == "string" and name or nil
  end

  table.sort(names)

  for _, name in ipairs(names) do
    parts[#parts + 1] = ("%s = %s"):format(name, write(value[name]))
  end

  return ("{ %s }"):format(table.concat(parts, ", "))
end

-- the controls of what a function takes, or of a struct's fields: each writes what it holds into arguments, by its name
local function controls(parameters, arguments)
  local rows = {}

  for i, parameter in ipairs(parameters) do
    local name = parameter.name
    local control

    local function set(value)
      arguments[name] = value
    end

    if parameter.type == "struct" then
      arguments[name] = arguments[name] or {}
      rows[i] = ui.section(name, { id = name }, ui.scope(name, controls, parameter.fields, arguments[name]))
    elseif parameter.type == "bool" then
      control = ui.toggle(arguments[name] or false, { id = name, onChange = set })
    elseif NUMBERS[parameter.type] then
      arguments[name] = arguments[name] or 0
      control = ui.number(arguments[name], { id = name, digits = NUMBERS[parameter.type], onChange = set })
    else
      control = ui.field(arguments[name] or "", { id = name, grow = 1, onChange = set })
    end

    rows[i] = rows[i] or ui.property(name, { tooltip = parameter.description }, { control })
  end

  return rows
end

local Remote = {}
Remote.__index = Remote

function Remote.create(panel)
  return setmetatable({ panel = panel, arguments = {}, answers = {} }, Remote)
end

function Remote:call(name)
  ecs.service.callOffered(name, self.arguments[name], function(result, why)
    self.answers[name] = why and { kind = "error", text = why } or { kind = "done", text = write(result) }
    self.panel:redraw()
  end)
end

function Remote:view()
  local sections = {}

  for i, offered in ipairs(ecs.service.listOffered()) do
    local name, answer = offered.name, self.answers[offered.name]
    self.arguments[name] = self.arguments[name] or {}

    sections[i] = ui.section(name, { id = name }, {
      ui.text(offered.description, { wrap = true }),
      ui.column({ gap = 4 }, ui.scope(name, controls, offered.parameters, self.arguments[name])),
      ui.row({}, { ui.button("Call", { id = name .. ":call", onClick = function() self:call(name) end }) }),
      answer and ui.notice(answer.kind, answer.text) or nil,
    })
  end

  return ui.scroll({ id = "functions", grow = 1 }, sections)
end

-- what the test reads: the answers, and where the controls are
function Remote:testState()
  local rects = {}

  for _, offered in ipairs(ecs.service.listOffered()) do
    rects[offered.name .. ":call"] = ui.rect(self.panel, offered.name .. ":call")

    for _, parameter in ipairs(offered.parameters) do
      local id = ("%s.%s"):format(offered.name, parameter.name)
      rects[id] = ui.rect(self.panel, id)
    end
  end

  return { answers = self.answers, rects = rects }
end

ecs.panel.registerType(ui.panelType({
  name = "panel",
  title = "Offered",

  create = Remote.create,

  view = Remote.view,

  testState = Remote.testState,
}))

ecs.service.register({
  list = { sig = "value<ecs.OfferedFunction[]>()", doc = "Gives the functions that the tool offers", fn = ecs.service.listOffered },
  call = {
    sig = "void(string name, value arguments, keep fn<void(value result, string error)> done)",
    doc = "Calls an offered function with arguments, a list or a table by their names",
    fn = ecs.service.callOffered,
  },
})

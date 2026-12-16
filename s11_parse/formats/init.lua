-- Writes a table in one of parse's formats, reads the text back and writes it again: the two texts are the same.
-- Each format holds other values, so each panel has a table that fits its format.

local ecs = require("ecs")
local parse = require("parse")
local ui = require("ui")

local samples = {
  -- JSON and TOML hold nested tables, lists, numbers and booleans; parse writes named fields sorted by name, so a table always gives the same text
  Json = { name = "Paint", size = { width = 800, height = 600 }, scale = 1.5, dark = true, tools = { "brush", "eraser" } },
  Toml = { name = "Paint", size = { width = 800, height = 600 }, scale = 1.5, dark = true, tools = { "brush", "eraser" } },
  -- INI holds sections of keys, and reads every value back as a text
  Ini = { name = "Paint", size = { width = 800, height = 600 } },
  -- .env holds keys with their texts
  Env = { NAME = "Paint", GREETING = "Hello, world" },
  -- CSV holds rows of fields; a field with a comma or a quote goes in quotes
  Csv = { { "tool", "key" }, { "brush", "B" }, { "eraser, soft", "E" } },
  -- XML holds elements, each a table of its name, its attributes and its children, which are elements and texts
  Xml = {
    name = "map",
    attributes = { version = "1.10", width = 2, height = 2 },
    children = {
      { name = "layer", attributes = { name = "Ground & sky" }, children = { { name = "data", attributes = { encoding = "csv" }, children = { "1,2,\n3,4" } } } },
      { name = "objectgroup", attributes = {}, children = {} },
    },
  },
}

-- a map as a tool such as Tiled writes it: the declaration, a comment, attributes in either quotes, elements that close themselves,
-- references, and a CDATA section
local map = [==[
<?xml version="1.0" encoding="UTF-8"?>
<!-- a map of two tiles -->
<map version='1.10' width="2">
 <tileset firstgid="1" source="terrain.tsx"/>
 <properties>
  <property name="title" value="&lt;Coin &amp; R&#252;n&gt;"/>
 </properties>
 <layer name="Ground"><data encoding="csv">
1,2
</data></layer>
 <script><![CDATA[if a < b then]]> &#x41;</script>
</map>
]==]

-- each format is a namespace of parse, with its read and write: parse.json.read and parse.json.write, and so on;
-- json.write takes whether to indent, and csv's functions take a separator, where an empty one is a comma
local function write(format, data)
  if format == "Json" then
    return parse.json.write(data, true)
  elseif format == "Csv" then
    return parse.csv.write(data, "")
  end

  return parse[format:lower()].write(data)
end

local function read(format, text)
  if format == "Csv" then
    return parse.csv.read(text, "")
  end

  return parse[format:lower()].read(text)
end

-- each panel's state is an object of Formats, whose functions are methods
local Formats = {}
Formats.__index = Formats

function Formats:convert()
  -- a function that fails gives nothing and why
  local text, problem = write(self.format, samples[self.format])
  local data = text and read(self.format, text)
  self.text = text or problem
  self.same = data ~= nil and write(self.format, data) == text
  self.panel.title = self.format
end

function Formats.create(panel, saved)
  local state = setmetatable({ panel = panel, format = saved and samples[saved.format] and saved.format or "Json" }, Formats)
  state:convert()

  -- a text that cannot be read gives nothing and why, with where it is
  local _, problem = parse.json.read('{ "name": "Paint", }}')
  state.problem = problem

  -- lists and tables nest at most 512 deep, so a text nested deeper fails too
  local _, deep = parse.json.read(("["):rep(100000) .. ("]"):rep(100000))
  state.deep = deep

  -- an XML text gives its element; the blanks between elements are left out
  state.map = parse.xml.read(map)

  -- each format fails on its own broken text, and says where: a TOML value left out, an INI section that is not closed, a .env value
  -- whose quote is not closed, and a CSV field whose quote is not closed,
  -- and an XML element that another's end tag closes
  state.broken = {
    Toml = select(2, parse.toml.read("name = \n")),
    Ini = select(2, parse.ini.read("[size\nwidth = 800\n")),
    Env = select(2, parse.env.read('NAME="Paint\n')),
    Csv = select(2, parse.csv.read('tool,key\n"brush,B\n', "")),
    Xml = select(2, parse.xml.read("<map>\n  <layer></map>")),
  }
  return state
end

function Formats:view()
  -- a text keeps its own lines; wrap also breaks them at spaces to fit the column, and a scroll shows what does not fit
  return ui.scroll({ id = "text", padding = 12, gap = 8 }, {
    ui.text(self.text, { wrap = true }),
    ui.text(self.same and "It reads back the same." or "It does not read back the same."),
    ui.text("A broken JSON text: " .. self.problem, { wrap = true }),
  })
end

function Formats:saveState()
  return { format = self.format, text = self.text, same = self.same, problem = self.problem, deep = self.deep, broken = self.broken, map = self.map }
end

ecs.panel.registerType(ui.panelType({
  name = "panel",
  title = "Formats",
  stateVersion = 1,

  create = Formats.create,

  view = Formats.view,

  saveState = Formats.saveState,
}))

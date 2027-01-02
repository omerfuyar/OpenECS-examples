-- A panel of controls built with the ui standard plugin: a button that counts its clicks, and the other elements ui offers.
-- A standard plugin ships with OpenECS for other plugins to build on: draw draws shapes and text, and ui builds user interfaces on it.

local ecs = require("ecs")
local ffi = require("ffi")
local draw = require("draw")

-- require with a plugin's name gives that plugin's functions; the manifest must depend on it, so it loads first
-- editors complete them from the definitions that the build writes, which .luarc.json names (README.md)
local ui = require("ui")

-- a style is a table of the props of an element's look, kept in a variable so elements share it; an element's style prop takes it, and the
-- element's own props win. ui.styles gives ui's own styles, which its standard views use too: view, item, title, heading and note
local LABELED = { gap = 8 }
local STYLES = ui.styles()

local FRUITS = { "Apple", "Banana", "Cherry" }
-- choices in folders, by "/": the dropdown opens the core's menu, with a submenu for each folder
local SNACKS = { "Fruit/Apple", "Fruit/Cherry", "Nut/Almond" }
-- more choices than a window holds, so the dropdown's popup scrolls; the last shows the same as the first, as a choice's number tells it apart
local ITEMS = {}
for i = 1, 40 do
  ITEMS[i] = "Item " .. i
end
ITEMS[41] = "Item 1"
local SIZES = { "S", "M", "L" }
local TABS = { "Options", "About", "Table" }
-- the tools of a scene's editor, which a selector of icons chooses between, as its bar does
local TOOLS = { "Move", "Turn", "Scale" }
-- the icons for a tool's bar: a tool's mark, and a player's buttons
local BAR_ICONS = { "move", "turn", "scale", "rect", "shape", "play", "playNode", "pause", "step", "stop", "grid", "window", "axes", "target", "sparkle",
  "motion", "eyedropper" }
local ICON_COLOR = "#E5C07B"
-- the pictures of files and folders, which a files panel draws large in its grid
local FILE_ICONS = { "folder", "folderPackage", "file", "fileText", "fileCode", "fileData", "fileNode", "fileSound", "fileFont", "fileShader", "fileSettings" }
const ITEM_COUNT = 40
local TAGS = { "Lua", "C", "SDL", "Clay", "libffi", "stb" }
-- the days of a plan, whose hours are wider than the panel
local DAYS = { "Mon", "Tue", "Wed", "Thu" }

-- the Table tab's columns and rows; the panel sorts the rows, and the table shows them in its order
local COLUMNS = { { id = "name", title = "Fruit" }, { id = "price", title = "Price" }, { id = "stock", title = "In stock" } }
local FRUIT_ROWS = { { name = "Cherry", price = 4.5, stock = 12, ordered = 20 }, { name = "Apple", price = 1.2, stock = 40, ordered = 0 },
  { name = "Banana", price = 0.8, stock = 25, ordered = 10 } }
-- the colours of the graph below the table, of the stock and of what is ordered, and of its line at the stock to buy more at
local STOCK_COLOR, ORDERED_COLOR, LINE_COLOR = "#61AFEF", "#98C379", "#E06C75"

-- the nodes of the About tab's tree; a node with children opens and closes
local NODES = {
  {
    id = "src",
    label = "src",
    children = {
      { id = "main", label = "main.c" },
      { id = "lib",  label = "lib",   children = { { id = "util", label = "util.c" } } },
    }
  },
  { id = "readme", label = "README.md" },
}

-- lib holds a hundred files, so its tree is long when it is open
for i = 2, 100 do
  NODES[1].children[2].children[i] = { id = "f" .. i, label = ("file%d.c"):format(i) }
end

-- the nodes by id, and the node of each id's parent, so the tree knows where a dragged node may land
local NODE_OF, PARENT_OF = {}, {}

local function index(nodes, parent)
  for _, node in ipairs(nodes) do
    NODE_OF[node.id], PARENT_OF[node.id] = node, parent

    if node.children then
      index(node.children, node)
    end
  end
end

index(NODES, nil)
-- the nodes that show while lib is closed, whose labels a rename changes, with their labels before it
local NAMED = { src = "src", main = "main.c", lib = "lib", readme = "README.md" }

-- whether a node is the one with an id, or one of its parents
local function holds(node, id)
  while id ~= nil do
    if id == node.id then
      return true
    end

    id = PARENT_OF[id] and PARENT_OF[id].id
  end

  return false
end

-- each panel's state is an object of Controls, whose functions are methods
local Controls = {}
Controls.__index = Controls

-- the tree's nodes: a node's marks are short labels at the end of its row, on or off; README.md has a star, and a padlock that
-- shows locked or open, which the panel keeps; the node that was renamed last has its new name
function Controls:nodesOf()
  for id, label in pairs(NAMED) do
    NODE_OF[id].label = self.renamed == id and self.newName or label
  end

  NODES[2].marks = {
    { id = "star", label = "Star", on = self.starred == true, tooltip = "A click stars the file, or takes the star off" },
    { id = "lock", label = { ui.icon(self.locked and "lock" or "lockOpen") }, on = self.locked == true, tooltip = "A click locks the file, or unlocks it" },
  }
  return NODES
end

-- the text that wraps, twice: alone in the column, and beside a label in a row
local NOTE = "Tab gives the keys to the next control and Shift+Tab to the one before. Return or Space presses the control that has them, " ..
  "Left and Right change a selector or a slider, and Escape takes the keys away. A field takes typing as soon as it has the keys. " ..
  "In a field, Home and End move the cursor to its start and end, Shift with them selects, and Ctrl+C, Ctrl+X and Ctrl+V copy, cut and paste."

-- the elements the test clicks, by id; their rectangles are saved, so the test finds them
local IDS = { "stand", "title", "button", "twice", "tab", "sound", "dark", "volume", "size", "fruit", "item", "snack", "basket", "count", "ratio", "fade", "ramp", "item:2", "name", "password", "code", "note", "beside", "tree:src", "tree:src:arrow", "tree:main", "tree:readme:star",
  "tree:readme:lock", "icon:eye", "icon:eyeClosed", "icon:lock", "icon:lockOpen", "lockButton", "icon:move", "icon:turn", "icon:scale", "icon:rect",
  "icon:shape", "icon:play", "icon:playNode", "icon:pause", "icon:step", "icon:stop", "icon:grid", "icon:window", "icon:axes", "icon:target", "icon:sparkle", "icon:motion", "icon:eyedropper", "icon:folder", "icon:folderPackage", "icon:file", "icon:fileText", "icon:fileCode", "icon:fileData", "icon:fileNode", "icon:fileSound", "icon:fileFont", "icon:fileShader", "icon:fileSettings", "icon:label", "icon:ring", "icon:dot", "tool",
  "tree", "tree:lib", "tree:f100", "table", "table:header", "table:1", "table:2", "table:3", "table:title:name", "table:title:price", "graph", "about",
  "tint", "tint:code", "noTint", "noTint:code", "swatch", "swatchReset", "colors:heading", "find", "tag:1", "tag:2", "tag:6", "file", "file:browse", "list", "cut", "lines", "cutLines", "cutSpans", "fits", "fitsColumn", "overflows", "overflowsColumn", "overflowsText", "fitsText", "fills", "fillsBar", "outer", "inner", "innerFirst",
  "countRow", "resetCount", "placeRow", "placeX", "placeY", "both", "bothSwitch", "bothPlaces", "bothSlide", "options", "notes", "notes:heading", "clear", "warn", "fix", "remarks", "remark", "remarkClear", "story", "picture", "tree:readme:name", "plan", "hour:1:1", "hour:1:12", "hour:4:1", "hour:4:12",
  "shortcut", "shortcut:question", "shortcut:use", "shortcut:cancel" }

-- a text that wraps into many lines, as wide as a scroll of the Controls tab lets it be: beside a scroll's bar, it takes more of them
local WRAPPED = "a b c d e f g h i j k l m n o p q r s t u v w x y z a b c d e f g h i j k l m n o p q r s t u v w x y z"

-- the rows of the Table tab, in the order the panel sorts them
function Controls:sorted()
  local rows = {}

  for i, row in ipairs(FRUIT_ROWS) do
    rows[i] = row
  end

  table.sort(rows, function(a, b)
    if self.ascending then
      return a[self.sort] < b[self.sort]
    end

    return a[self.sort] > b[self.sort]
  end)

  return rows
end

-- the stock of each row and what is ordered of it, in the table's order, for the graph
function Controls:supplies()
  local values = {}

  for i, row in ipairs(self:sorted()) do
    values[i] = { row.stock, row.ordered }
  end

  return values
end

-- the chosen items of a table or a tree after a press, which says how it chose: the item alone, with Ctrl also the others or the others without it,
-- and with Shift those from the first chosen one to it. The first is where Up, Down and the next Shift go on from
local function choose(chosen, item, how, between)
  if how == "range" then
    return between
  elseif how ~= "toggle" then
    return { item }
  end

  local others = {}

  for _, other in ipairs(chosen) do
    others[#others + 1] = other ~= item and other or nil
  end

  if #others == #chosen then
    table.insert(others, 1, item)
  end

  return others
end

-- the fruits whose names hold a text, ignoring case, for the finder
local function matching(query)
  local found = {}

  for i, fruit in ipairs(FRUITS) do
    if fruit:lower():find(query:lower(), 1, true) then
      found[#found + 1] = i
    end
  end

  return found
end

-- opens the finder: a popup below the Find button that shows ui's elements, as a panel does, a field and the fruits that hold its text;
-- the field has the keys at once, Return chooses the first fruit, and a click on a row chooses it
function Controls:openFinder()
  local button = ui.rect(self.panel, "find")

  if not button then
    return
  end

  self.query = ""
  local popup

  local function choose(index)
    self.fruit = index
    popup:close()
    self.panel:redraw()
  end

  popup = ui.popup(self.panel, {
    anchor = { x = button.x * self.scale, y = button.y * self.scale, height = button.height * self.scale },
    width = 160,
    height = 120,
    edit = "query",
    -- its look: the colour selected behind its elements, and no line around it, in place of ui's overlay and frame
    background = "selected",
    border = false,
    view = function()
      local rows = {}
      local found = matching(self.query)

      -- each row shows a tooltip, as an element of a panel does; the list's onClick chooses the clicked row's fruit, and its onDrag drags a
      -- fruit out of the popup, onto the Fruit dropdown; a list scrolls, so it grows into the popup's room, and builds only the rows in view, as
      -- a panel's long list does
      local first, last = ui.range(popup --[[@as ecs.Panel]], "matches", #found)

      for i = first, last do
        rows[#rows + 1] = ui.row({ id = "match:" .. i, tooltip = "Drag it onto Fruit to choose it" }, { ui.text(FRUITS[found[i]]) })
      end

      -- ui gives the popup its background and frame, so its elements need only room around them
      return ui.column({ padding = 8, gap = 4, grow = 1 }, {
        ui.field(self.query, { id = "query", placeholder = "A fruit", onChange = function(text) self.query = text end,
          onSubmit = function(text)
            local found = matching(text)

            if found[1] then
              choose(found[1])
            end
          end }),
        ui.list({ id = "matches", count = #found, first = first, grow = 1, onClick = function(i) choose(found[i]) end,
          onDrag = function(i) return "example.fruit", found[i] end }, rows),
      })
    end,
    closed = function()
      self.finder = nil
    end,
  })
  self.finder = popup
end

-- the state a new panel starts with: the value of each control, and the rectangles of the elements the test clicks
local START = {
  clicks = 0,
  doubled = 0,
  untaken = 0,
  sound = false,
  dark = true,
  volume = 0.5,
  kept = 0.5,
  volumeDragging = false,
  countDragging = false,
  size = 2,
  fruit = 1,
  fruitChanges = 0,
  listChanges = 0,
  item = 1,
  snack = 1,
  basket = "Small",
  shortcut = "B",
  count = 3,
  ratio = 2 / 3,
  placeX = 128.25,
  placeY = -1234.567,
  fade = { { x = 0, y = 0 }, { x = 1, y = 1 } },
  ramp = { { position = 0, color = "#000000FF" }, { position = 1, color = "#FFFFFFFF" } },
  tab = 1,
  tool = 1,
  selected = 1,
  name = "",
  password = "",
  code = "",
  remark = "",
  story = "",
  picture = "holiday.png", -- a file's name, and how often its field was left as it was
  left = 0,
  file = "",
  nodes = { "readme" },
  rows = {},
  open = {},
  sort = "name",
  ascending = true,
  tint = "#3366CC",
  colors = true,
}

-- a copy of a table and of the tables in it, so each panel changes its own state, not START
local function copy(value)
  if type(value) ~= "table" then
    return value
  end

  local result = {}

  for key, item in pairs(value) do
    result[key] = copy(item)
  end

  return result
end

-- the tint's swatch: an image of two pixels side by side, which draw.newImage makes in memory and ui.image shows as it shows an image file.
-- When the tint changes, the panel makes a new image and frees the old one with draw.freeImage; ui frees what it kept of the old one, such as
-- its texture on the GPU, after the show that no longer draws it
function Controls:swatch()
  if self.swatchOf ~= self.tint then
    local old = self.swatchImage
    -- each pixel is ARGB: opaque, then the tint's red, green and blue
    local pixel = 0xFF000000 + (tonumber(self.tint:sub(2, 7), 16) or 0)
    self.swatchImage, self.swatchOf = draw.newImage(2, 1, ffi.new("uint32_t[2]", pixel, pixel)), self.tint

    if old then
      draw.freeImage(old)
    end
  end

  return self.swatchImage
end

function Controls.create(panel)
  local controls = setmetatable(copy(START), Controls)
  controls.panel = panel
  -- the panel takes the tree's nodes and the finder's fruits that are dragged onto it, as data of the core's drag and drop
  panel:acceptDrops({ "example.node", "example.fruit" })
  return controls
end

-- draw runs only when the panel needs drawing; a panel type that draws every frame says continuous = true
-- ui lays out and draws the elements that draw describes each time, so the panel keeps only its own state
function Controls:view(surface)
  self.scale = surface.scale
  -- pixels, or gpu when the setting ui.gpu puts ui's panels on the GPU
  self.surface = surface.type
  -- each callback changes the panel's self; ui then asks the core to draw the panel again
  local function set(key)
    return function(value)
      self[key] = value
    end
  end

  -- onCancel runs when Escape ends a drag, in place of giving onSubmit the value that the drag started from; the panel kept none of the drag's here,
  -- so there is nothing to put back
  local function cancelled(id)
    return function()
      self.cancelled = id
    end
  end

  local function setBoth(on)
    self.sound, self.dark = on, on
  end

  -- the number of both places, nil while they differ; Escape during the drag of a slider that had no value gives nil back
  local place = self.placeX == self.placeY and self.placeX or nil

  local function setPlaces(value)
    if value then
      self.placeX, self.placeY = value, value
    end
  end

  local items, tags, barIcons = {}, {}, {}

  for i, text in ipairs(TAGS) do
    tags[i] = ui.button(text, { id = "tag:" .. i })
  end

  local days = {}
  for day, name in ipairs(DAYS) do
    local row = { ui.text(name, { width = 40 }) }

    for hour = 1, 12 do
      row[#row + 1] = ui.button(("%02d:00"):format(hour + 7), { id = ("hour:%d:%d"):format(day, hour), onClick = function() self.hour = day .. ":" .. hour end })
    end

    days[day] = ui.row({ gap = 4 }, row)
  end

  for i, name in ipairs(BAR_ICONS) do
    barIcons[i] = ui.icon(name, { id = "icon:" .. name, color = ICON_COLOR })
  end

  -- files' and folders' pictures, drawn large with a width and a height; a label is written small inside one, as a file's ending on its page
  local fileIcons = {}
  for i, name in ipairs(FILE_ICONS) do
    fileIcons[i] = ui.icon(name, { id = "icon:" .. name, color = ICON_COLOR, width = 32, height = 32 })
  end
  fileIcons[#fileIcons + 1] = ui.icon("file", { id = "icon:label", label = "ZIP", color = ICON_COLOR, width = 32, height = 32 })
  -- an icon that the plugin registered, drawn as ui's own are
  fileIcons[#fileIcons + 1] = ui.icon("button.ring", { id = "icon:ring", color = ICON_COLOR, width = 32, height = 32 })
  fileIcons[#fileIcons + 1] = ui.icon("button.dot", { id = "icon:dot", color = ICON_COLOR, width = 32, height = 32 })

  -- a selector's choices are labels, as a button's: an icon alone makes a choice as narrow as the icon with padding beside it; tooltips
  -- and keys, one for each choice, name each in the tooltip over it, and a choice without a text of its own shows tooltip
  barIcons[#barIcons + 1] = ui.selector(self.tool, { { ui.icon("move") }, { ui.icon("turn") }, { ui.icon("scale") } },
    { id = "tool", tooltip = "The tool", tooltips = { "Move", "Turn" }, keys = { "W", "E", "R" }, onChange = set("tool") })

  -- a long list builds only the items in view and near it, which ui.range gives; the list gets count, its number of items, and first
  local first, last = ui.range(self.panel, "list", ITEM_COUNT)

  for i = first, last do
    items[#items + 1] = ui.text(("Item %d"):format(i), { id = "item:" .. i })
  end

  -- a right click that no other element takes reaches the root's onMenu, which opens the core's menu at the pointer: a heading names the
  -- entries below it, a dimmed entry says why in its tooltip, and a line sets the next entries apart
  local function menu()
    self.panel:openMenu({
      { label = "Clicks", heading = true },
      { label = "Add a click", onClick = function() self.clicks = self.clicks + 1 end },
      { label = "Reset the clicks", enabled = self.clicks > 0, tooltip = self.clicks == 0 and "There are no clicks to reset" or nil, onClick = function()
        self.clicks = 0
      end },
      { line = true },
      -- an entry with entries is a submenu, which opens beside the menu, and the menu stays open
      { label = "More", entries = {
        { label = "Add ten clicks", tooltip = "Ten at once", onClick = function() self.clicks = self.clicks + 10 end },
        -- submenus nest as deep as a plugin gives them
        { label = "Even more", entries = { { label = "Much more", entries = { { label = "Most", entries = { { label = "All", entries = {
          { label = "Add a hundred clicks", onClick = function() self.clicks = self.clicks + 100 end },
          { label = "Déjà vu", tooltip = "Twice as many", onClick = function() self.clicks = self.clicks * 2 end },
        } } } } } } } },
      } },
    })
  end

  return ui.column({ style = STYLES.view, onMenu = menu }, {
    -- an image of draw, made in memory, fits its width and height keeping its shape, as an image file does: two pixels by one fill the width
    ui.row({ gap = 8, align = "center" }, {
      -- a title is larger than the text, and a note smaller, by the textScale of ui's styles, so both keep their size beside the text when the
      -- user changes ecs.fontSize
      ui.text(("Clicked %d times"):format(self.clicks), { id = "title", style = STYLES.title }),
      -- a clickable row is a control: near the panel's top edge, ui tells the core where it is, so the core's grip does not cover it; cursor
      -- gives the pointer another shape over it, here the hand
      ui.row({ id = "swatchReset", cursor = "pointer", tooltip = "The tint; a click gives back the first", onClick = function()
        self.tint = "#3366CC"
      end }, { ui.image(self:swatch(), { id = "swatch", width = 24, height = 24 }) }),
    }),
    -- a tooltip shows when the pointer rests on its element
    ui.button("Click me", {
      id = "button",
      tooltip = "Counts the clicks in the panel's title",
      onClick = function()
        self.clicks += 1
        self.panel.title = ("Controls (%d)"):format(self.clicks)
      end,
    }),
    -- a clickable row's onClick gets how many quick presses in a row made the click, as the system counts them: 2 for a double click
    ui.row({ id = "twice", tooltip = "Counts double clicks", onClick = function(clicks)
      if clicks >= 2 then
        self.doubled = self.doubled + 1
      end
    end }, { ui.text(("Double-clicked %d times"):format(self.doubled)) }),
    ui.separator(),
    -- tabs choose what shows below them; the panel keeps the chosen one and describes only its elements
    ui.tabs(self.tab, TABS, { id = "tab", onChange = set("tab") }),
    -- a table lines its cells up below its columns' titles; a click on a title sorts by that column, and a second one reverses the order;
    -- with maxHeight, its few rows take no more room than they need, and more than it holds scroll
    TABS[self.tab] == "Table" and ui.column({ gap = 8 }, {
    ui.table(COLUMNS, self:sorted(),
      {
        id = "table",
        maxHeight = 90,
        grow = 0,
        stretch = true,
        border = "frame",
        sort = self.sort,
        ascending = self.ascending,
        -- the table chooses many rows, as the tree chooses many nodes: selected is the list of the chosen ones
        selected = self.rows,
        onSelect = function(row, how, between)
          self.rows = choose(self.rows, row, how, between)
        end,
        onSort = function(column)
          self.ascending = column ~= self.sort or not self.ascending
          self.sort, self.rows = column, {}
        end
      }),
      -- a graph draws a bar for each row, as high as its share of the highest; a bar of several numbers stacks them, each in its colour, here the
      -- stock and what is ordered on top of it; a line marks a value across the bars, with its label at its right end; onHover gets the number of
      -- the bar under the pointer, which ui lights, and nil once the pointer is over none
      ui.graph(self:supplies(), { id = "graph", height = 46, colors = { STOCK_COLOR, ORDERED_COLOR }, lines = { { value = 20, color = LINE_COLOR, label = "20" } },
        onHover = function(bar) self.bar = bar end }),
      -- a section without open is kept by ui, open at first, in the panel's saved state; an icon stands before its title, and a child with
      -- slot = "heading" at its heading's right. A notice is a line of a kind, info, done, warning or error, with its icon and colour, and
      -- its children at its right
      ui.section("Notes", { id = "notes", icon = "info" }, {
        ui.button("Clear", { id = "clear", slot = "heading", onClick = function() self.cleared = true end }),
        ui.notice("warning", "The file is missing.", { id = "warn" }, { ui.button("Fix", { id = "fix", onClick = function() self.fixed = true end }) }),
        ui.notice("done", "Saved.", { id = "saved" }),
      }),
      -- a key element shows a key combination, which a click on it and a key press change, whatever the key runs. With asks, for a key that will run
      -- something of the panel's, one that runs something already is asked about first, in a line under the row; scope is where the key would work, here
      -- after the core prefix
      ui.property("Key after the prefix", nil, {
        ui.key(self.shortcut, { id = "shortcut", grow = 1, asks = true, scope = "prefix", onChange = set("shortcut") }),
      }),
      -- a scroll element's bar takes its room only when its children do not fit: the first's column has the whole width, the second's less
      ui.row({ gap = 8 }, {
        ui.scroll({ id = "fits", width = 120, height = 200 }, {
          ui.column({ id = "fitsColumn" }, { ui.text("One"), ui.text(WRAPPED, { id = "fitsText", wrap = true }) }),
        }),
        ui.scroll({ id = "overflows", width = 120, height = 60 }, {
          ui.column({ id = "overflowsColumn" }, { ui.text("One"), ui.text("Two"), ui.text("Three"), ui.text("Four"), ui.text("Five"),
            ui.text(WRAPPED, { id = "overflowsText", wrap = true }) }),
        }),
        -- a child that grows shares the room that the scroll's view has beyond its children, so a bar in a scroll fills it
        ui.scroll({ id = "fills", width = 120, height = 60 }, { ui.row({ id = "fillsBar", style = STYLES.bar, grow = 1 }, { ui.text("Bar") }) }),
        -- a list in a scroll shows all its items, which the scroll scrolls; in a column with a height, it scrolls them itself
        ui.scroll({ id = "outer", width = 120, height = 60 }, {
          ui.column({ height = 40, grow = 1 }, { ui.list({ id = "inner", grow = 1 }, { ui.text("One", { id = "innerFirst" }), ui.text("Two"), ui.text("Three"), ui.text("Four"), ui.text("Five") }) }),
        }),
      }),
    }) or
    -- a tree shows its open nodes' children below them; the panel keeps which nodes are open, and the chosen one
    TABS[self.tab] == "About" and ui.column({ gap = 8 }, {
      -- a text of spans mixes styles; a click on a span with a link gives the link to onLink
      ui.text({ "The controls of ", { text = "ui", bold = true }, ", each changing the panel's self: ", { text = "ui's design", link = "https://github.com/omerfuyar/OpenECS-std/blob/dev/docs/design/01-draw-and-ui.md#5-ui" } },
        { id = "about", color = "textDim", onLink = set("link") }),
      -- icons are small pictures drawn from shapes, a line of text high, in a colour
      ui.row({ gap = 8 }, {
        ui.icon("eye", { id = "icon:eye", tooltip = "Shown" }),
        ui.icon("eyeClosed", { id = "icon:eyeClosed", tooltip = "Hidden" }),
        ui.icon("lock", { id = "icon:lock", color = "accent", tooltip = "Locked" }),
        ui.icon("lockOpen", { id = "icon:lockOpen", tooltip = "Open" }),
        -- a label is a text, or spans of words and pictures, wherever one shows: a button's, a tree's node and mark, a section's title
        ui.button({ ui.icon(self.locked and "lock" or "lockOpen"), self.locked and " Unlock" or " Lock" },
          { id = "lockButton", onClick = function() self.locked = not self.locked end }),
      }),
      -- the icons of a tool's bar, and a selector of tools by their icons
      ui.row({ gap = 8 }, barIcons),
      ui.row({ gap = 4, wrap = true }, fileIcons),
      -- a tree is given every node, and builds only the rows in view and near it; it is as tall as its rows, up to maxHeight, and then scrolls
      ui.tree(self:nodesOf(),
        {
          id = "tree",
          maxHeight = 110,
          grow = 0,
          border = "frame",
          open = self.open,
          -- the tree chooses many nodes: selected is the list of the chosen ones; a press with Ctrl adds a node or takes it out, and one with Shift
          -- chooses the shown nodes from the first chosen one to it
          selected = self.nodes,
          onSelect = function(id, how, between)
            self.nodes = choose(self.nodes, id, how, between)
          end,
          onToggle = function(id, open)
            self.open[id] = open or nil
          end,
          -- a double click on a node, or Return, opens it (OpenECS-std DESIGN 5)
          onOpen = function(id)
            self.opened = id
          end,
          -- a click on a mark gives its node, the mark and its new self, and does not choose the node
          onMark = function(_, mark, on)
            if mark == "lock" then
              self.locked = on
            else
              self.starred = on
            end
          end,
          -- a right click on a node chooses it, unless it is chosen, and gives its id, and the tree opens a menu about the node at the pointer;
          -- typing into the menu searches its entries and its submenus' (OpenECS DESIGN 6.8)
          onMenu = function(id)
            self.menuNode = id
            self.panel:openMenu({
              -- the menu runs its entry outside the panel's own events, after which ui draws, so the panel asks for a draw
              { label = "Rename", onClick = function()
                self.renaming = id
                self.panel:redraw()
              end },
              { label = "Mark as", entries = {
                { label = "Done", onClick = function() self.marked = "done" end },
                { label = "Draft", onClick = function() self.marked = "draft" end },
              } },
            })
          end,
          -- the node that renaming names shows a field in place of its label, which gets the keys with the name selected; onRename gets the name, or
          -- nil when the user left it as it was, and gives false to keep typing
          renaming = self.renaming,
          onRename = function(id, name)
            if name == "" then
              return false
            elseif name then
              self.renamed, self.newName = id, name
            end

            self.renaming = nil
          end,
          -- a press on a node and a move of the pointer drag what onDrag gives, as data of the core's drag and drop
          onDrag = function(id)
            return "example.node", id
          end,
          -- a node dropped on the tree gives the node it landed on, and where: before it, into it, or after it, by where on its row
          onDrop = function(id, where, _, value)
            self.dropped = { node = value, where = where, on = id }
          end,
          -- while a node is dragged, the tree asks where it may land, with what onDrop would get: a node may not land on itself or inside
          -- itself, so false refuses it, and the tree marks nothing there; a file holds nothing, so a node dropped into one goes after it
          onDragOver = function(id, where, _, value)
            if id ~= nil and holds(NODE_OF[value], id) then
              return false
            elseif where == "into" and not NODE_OF[id].children then
              return "after"
            end
          end,
        }),
      -- a row with wrap = true puts the children that do not fit the rest of a line on the next line, as a toolbar does in a narrow panel;
      -- this one is in a narrow column, so its buttons take two lines
      ui.row({ gap = 8 }, {
        ui.column({ width = 160 }, { ui.row({ wrap = true, gap = 4 }, tags) }),
        -- selectTo selects the start of a field's text once Tab or ui.edit gives it the keys, here a file's name without its ending, which most
        -- renames keep; onCancel runs when the user leaves the field without a new text, with Escape or by going elsewhere
        ui.text("Picture"),
        ui.field(self.picture, {
          id = "picture",
          width = 160,
          selectTo = #self.picture:gsub("%.[^.]*$", ""),
          onSubmit = set("picture"),
          onCancel = function() self.left += 1 end,
        }),
      }),
      -- a text with maxLines wraps, and shows at most that many lines; the last one ends with an ellipsis when more follow, as a long
      -- file's name does under its icon. Spans do the same
      ui.column({ width = 160 }, {
        ui.text(NOTE, { id = "cut", maxLines = 2 }),
        ui.text("Lua\nLua", { id = "lines" }),
        ui.text("Lua\nLua\nC", { id = "cutLines", maxLines = 2 }),
        ui.text({ "Lua\n", { text = "Lua\nC" } }, { id = "cutSpans", maxLines = 2 }),
      }),
      -- a field with wrap holds several lines, which Shift+Return starts, as its tooltip says after its own text, and is as tall as they are;
      -- with maxLines, it is at most that many lines tall, and scrolls while it is edited. What stands beside it is centred on its first line,
      -- and the scroll element around it keeps the cursor in view
      ui.row({ gap = 8 }, {
        ui.scroll({ id = "remarks", height = 72, gap = 6 }, {
          ui.property("Remark", {}, {
            ui.field(self.remark, { id = "remark", maxLines = 3, placeholder = "A few lines", tooltip = "What to remember", onChange = set("remark") }),
            ui.button("Clear", { id = "remarkClear", slot = "end", onClick = function() self.remark = "" end }),
          }),
          ui.property("Story", {}, { ui.field(self.story, { id = "story", wrap = true, onChange = set("story") }) }),
        }),
        -- with horizontal = true, a scroll element scrolls sideways too, so its rows are as wide as they need: Shift and the wheel, a
        -- sideways swipe or the bar at its bottom shows the hours that do not fit
        ui.scroll({ id = "plan", horizontal = true, width = 320, height = 72, grow = 0, gap = 4 }, days),
        -- with vertical, a slider stands, as a mixer's fader; level shows a number beside it that the user does not set, here half of the
        -- volume, and a double click gives the slider its reset
        ui.slider(self.volume, { id = "stand", vertical = true, height = 72, step = 0.1, level = self.volume / 2, reset = 0.5, onSubmit = function(value)
          self.volume, self.kept = value, value
        end }),
      }),
    -- a section with fold = false is a box whose heading does not fold
    }) or ui.section("Options", { id = "options", fold = false }, {
      ui.row({ gap = 16 }, {
        ui.toggle(self.sound, { id = "sound", label = "Sound", onChange = set("sound") }),
        ui.toggle(self.dark, { id = "dark", label = "Dark", look = "switch", onChange = set("dark") }),
      }),
      ui.row({ style = LABELED },
        { ui.text("Volume"), ui.slider(self.volume,
          -- onChange would get each value of a drag; onSubmit gets the one that its release ends on, which a tool keeps as one change,
          -- and the slider shows the dragged value until then
          -- onChange's second tells whether a drag gave the value, as a tool shows a dragged value at once
          { id = "volume", step = 0.1, grow = 1, onChange = function(_, dragging)
            self.volumeDragging = dragging
          end, onSubmit = function(value)
            self.volume, self.kept = value, value
          end, onCancel = cancelled("volume") }) }),
      ui.row({ style = LABELED },
        { ui.text("Size"), ui.selector(self.size, SIZES, { id = "size", onChange = set("size") }) }),
      ui.row({ style = LABELED },
        { ui.text("Fruit"), ui.dropdown(self.fruit, FRUITS, { id = "fruit",
          -- onChange runs only when the user chooses another fruit, so choosing the chosen one again counts nothing
          onChange = function(fruit)
            self.fruit, self.fruitChanges = fruit, self.fruitChanges + 1
          end,
          -- a fruit dragged from the finder and dropped on the dropdown chooses it
          onDrop = function(_, value) self.fruit = value end }),
          -- ui.popup opens a popup of ui's elements, which the panel describes as it describes its own
          ui.button("Find", { id = "find", onClick = function() self:openFinder() end }) }),
      ui.row({ style = LABELED },
        { ui.text("Item"), ui.dropdown(self.item, ITEMS, { id = "item", onChange = set("item") }),
          ui.dropdown(self.snack, SNACKS, { id = "snack", folders = "/", onChange = set("snack") }),
          -- a dropdown with onOpen opens a menu of the plugin's own below it, here one whose first entry makes a basket named by the menu's
          -- search; it shows the chosen one's text
          ui.dropdown(1, { self.basket }, { id = "basket", onOpen = function(x, y)
            self.panel:openMenuAt({
              { label = "New basket", named = true, onClick = function() self.basket = ecs.menu.search() or "" end },
              { label = "Small", checked = self.basket == "Small", onClick = function() self.basket = "Small" end },
            }, x, y)
          end }) }),
      -- a number field takes a number from min to max: Return gives what is typed to onSubmit, and Up and Down change it by step;
      -- onChange gets the number at each edit, with whether a drag sideways gave it second
      -- a property is a label and its controls, at the row's right edge; the label takes two fifths of the row, so every property's controls start at one place.
      -- A number shows at most 3 digits after the point, and unit shows dimmed beside it; a note is a dimmed
      -- line under the row, such as a description that must be read, not only hovered
      ui.property("Count", { id = "countRow", tooltip = "How many, from 0 to 10", note = "Up and Down change it by one" }, {
        ui.number(self.count, { id = "count", min = 0, max = 10, step = 1, unit = "px", onChange = function(_, dragging)
          self.countDragging = dragging
        end, onSubmit = set("count") }),
        -- digits shows at most 2 digits after the point while the number is not typed in; an optional number may be emptied, which gives nil
        -- valid = false marks a number as wrong, here one below 0, as it does a field's text
        ui.number(self.ratio or nil, { id = "ratio", digits = 2, width = 90, optional = true, placeholder = "none", valid = not self.ratioWrong,
          onChange = function(value) self.ratioWrong = value < 0 end,
          onSubmit = function(value)
            if value and value < 0 then
              return false
            end
            self.ratio = value or false
          end }),
        -- a child with slot = "end" stands after the others, such as a button that resets the value
        ui.button({ { icon = "reset" } }, { id = "resetCount", slot = "end", tooltip = "Reset", onClick = function() self.count = 3 end }),
      }),
      -- two numbers share the controls' part. In a narrow panel their digits after the point go first, and the tooltip then shows the whole
      -- number; where four digits of each have no room beside each other, the second goes on to a line of its own
      ui.property("Place", { id = "placeRow" }, {
        ui.number(self.placeX, { id = "placeX", onSubmit = set("placeX") }),
        ui.number(self.placeY, { id = "placeY", onSubmit = set("placeY") }),
      }),
      -- one control of several things, as of the things that are chosen: here of Sound and Dark, and of the two numbers above. While one of the two is
      -- on, mixed shows a dash, or the switch's knob in the middle, and a click then turns both on; and while the two numbers differ, nil gives an
      -- empty field and a slider without a knob, until the user types or presses one number for both
      ui.property("Both", {}, {
        ui.toggle(self.sound and self.dark, { id = "both", mixed = self.sound ~= self.dark, onChange = setBoth }),
        ui.toggle(self.sound and self.dark, { id = "bothSwitch", look = "switch", mixed = self.sound ~= self.dark, onChange = setBoth }),
        ui.number(place, { id = "bothPlaces", min = -200, onSubmit = setPlaces, onCancel = cancelled("bothPlaces") }),
        ui.slider(place, { id = "bothSlide", min = -200, max = 200, step = 1, onSubmit = setPlaces }),
      }),
      -- a curve through points: a press on the empty part adds a point and drags it, a double click takes one away, the chosen point's
      -- handle sets its slope, and a right click on a point opens a menu of its blend and its slope; onChange gets the points of a drag, and
      -- onSubmit those that the edit ends on; lines divide its field into 7 columns across and 2 rows up
      ui.row({ style = LABELED },
        { ui.text("Fade"), ui.curve(self.fade, { id = "fade", height = 48, grow = 1, smooth = true, columns = 7, rows = 2, onChange = function(_, dragging)
          self.fadeDragging = dragging
        end, onSubmit = set("fade") }) }),
      -- a colour ramp: a press on the bar adds a stop and drags it, a press on a marker chooses it, which the plugin keeps as selected, and a
      -- marker dragged off below, or Delete, takes it away; onChange gets the stops of a drag, and onSubmit those that the edit ends on
      ui.row({ style = LABELED },
        { ui.text("Ramp"), ui.gradient(self.ramp, { id = "ramp", grow = 1, selected = self.rampChosen, onSelect = set("rampChosen"), onSubmit = set("ramp"), onCancel = cancelled("ramp") }) }),
      -- a section's heading shows and hides what is below it, at a click, which gives onChange the new state, as a toggle does; the panel
      -- keeps whether it is open
      -- a colour element is a swatch, which a click opens in a picker, and a field of its code; onChange gets the colour a press in the
      -- picker ends on, or a typed code. The heading is a label, which holds pictures a line high beside its words: here the tint's swatch, an
      -- image of draw as ui.image takes, so a closed section shows the tint too
      ui.section({ "Colour ", { image = self:swatch() } }, { id = "colors", open = self.colors, onChange = set("colors") }, {
        ui.row({ style = LABELED }, { ui.text("Tint"), ui.color(self.tint, { id = "tint", onChange = set("tint") }) }),
        -- an empty text is an empty swatch, as values that differ show; in a property, the swatch fills the controls' part, as a field does
        ui.property("None", {}, { ui.color("", { id = "noTint", tooltip = "No colour" }) }),
      }),
    }),
    ui.list(
      {
        id = "list",
        anchor = "start",
        count = ITEM_COUNT,
        first = first,
        height = 90,
        grow = 0,
        border = "frame",
        selected = self.selected,
        -- a press gives onSelect the item it chooses, also the chosen one, so the panel counts only the presses that choose another
        onSelect = function(item)
          self.listChanges = self.listChanges + (item ~= self.selected and 1 or 0)
          self.selected = item
        end,
      },
      items),
    -- a path is a field with a button that opens the system's file dialog; the chosen file goes to onSubmit, as a typed path does at Return
    ui.row({ style = LABELED }, { ui.text("File"), ui.path(self.file, { id = "file", grow = 1, pattern = "lua", onSubmit = set("file") }) }),
    -- a field keeps what is typed while it has the keys; Left, Right, Home and End move its cursor, Shift with them selects, and Ctrl+C, Ctrl+X and Ctrl+V copy, cut and paste
    -- a field with secret = true shows a dot for each character, and Ctrl+C and Ctrl+X copy nothing from it
    ui.row({ style = LABELED }, {
      ui.text("Name"), ui.field(self.name, { id = "name", grow = 1, placeholder = "Your name", onChange = set("name"), onSubmit = set("submitted") }),
      ui.text("Password"), ui.field(self.password, { id = "password", grow = 1, secret = true, onChange = set("password") }),
      -- a disabled element is dimmed, and takes neither the pointer nor the keys, nor a stop of Tab
      ui.text("Code"), ui.field(self.code, { id = "code", width = 60, disabled = true, onChange = set("code") }),
    }),
    -- text with wrap = true breaks into lines at the width of its column
    ui.text(NOTE, { id = "note", style = STYLES.note, wrap = true }),
    -- in a row, wrapped text and columns share what the other children leave, and a growing column's text breaks at the width it grows to
    ui.row({ gap = 8 }, { ui.text("Keys", { wrap = true }), ui.column({ grow = 1 }, { ui.text(NOTE, { id = "beside", style = STYLES.note, wrap = true }) }) }),
  })
end

-- the rectangles of the elements in the last show, in the panel's surface pixels; ui.rect gives nil for an element that is not shown, such as one
-- on another tab
local function rects(panel, scale)
  local found = {}

  for _, id in ipairs(IDS) do
    local rect = ui.rect(panel, id)
    found[id] = rect and { x = rect.x * scale, y = rect.y * scale, width = rect.width * scale, height = rect.height * scale }
  end

  return found
end

-- the values and the rectangles are saved, so the test can read them
-- what a test reads of the panel; the panel reads nothing back when it opens again, so it saves nothing, and the session keeps none
-- of this (OpenECS DESIGN 4.1)
function Controls:testState()
  -- the second row of the finder, in its popup's pixels; ui's functions take a popup of ui.popup in place of a panel
  local second = self.finder and ui.rect(self.finder --[[@as ecs.Panel]], "match:2")
  return {
    surface = self.surface,
    -- how large ui draws its texts, which a panel that draws text itself asks for
    textSizes = { text = ui.textSize(1), title = ui.textSize(STYLES.title.textScale), note = ui.textSize(STYLES.note.textScale) },
    -- the pointer's shape that ui gave the panel, two arrows across over the number (OpenECS DESIGN 4)
    cursor = self.panel.cursor,
    clicks = self.clicks,
    doubled = self.doubled,
    untaken = self.untaken,
    sound = self.sound,
    volume = self.volume,
    kept = self.kept,
    dark = self.dark,
    cancelled = self.cancelled,
    volumeDragging = self.volumeDragging,
    countDragging = self.countDragging,
    dropped = self.dropped,
    renaming = self.renaming,
    renamed = self.renamed,
    newName = self.newName,
    picture = self.picture,
    left = self.left,
    marked = self.marked,
    size = SIZES[self.size],
    fruit = FRUITS[self.fruit],
    fruitChanges = self.fruitChanges,
    listChanges = self.listChanges,
    submitted = self.submitted,
    password = self.password,
    code = self.code,
    remark = self.remark,
    story = self.story,
    finding = self.finder ~= nil and self.query or nil,
    secondMatch = second and { x = second.x * self.scale, y = second.y * self.scale, width = second.width * self.scale, height = second.height * self.scale },
    item = ITEMS[self.item],
    itemNumber = self.item,
    snack = SNACKS[self.snack],
    basket = self.basket,
    count = self.count,
    ratio = self.ratio or nil,
    placeX = self.placeX,
    placeY = self.placeY,
    fade = self.fade,
    fadeDragging = self.fadeDragging,
    ramp = self.ramp,
    rampChosen = self.rampChosen or 0,
    tab = TABS[self.tab],
    tool = TOOLS[self.tool],
    tip = ui.tooltip(self.panel),
    inspected = ui.inspected(self.panel),
    selected = self.selected,
    name = self.name,
    file = self.file,
    node = self.nodes[1],
    nodes = self.nodes,
    menuNode = self.menuNode,
    opened = self.opened,
    -- the list has anchor = "start", so it keeps the item at the top of its view in place as items come before it; ui.anchored names
    -- that item while the list is scrolled away from its start, and ui.anchorMoved, before ui.range, would give its number when items came
    anchored = ui.anchored(self.panel, "list"),
    starred = self.starred == true,
    locked = self.locked == true,
    open = self.open,
    sort = self.sort,
    ascending = self.ascending,
    row = self.rows[1],
    rows = self.rows,
    first = TABS[self.tab] == "Table" and self:sorted()[1].name or nil,
    link = self.link,
    tint = self.tint,
    colors = self.colors,
    cleared = self.cleared,
    fixed = self.fixed,
    bar = self.bar or 0,
    shortcut = self.shortcut,
    question = ui.question(self.panel), -- what the key element asks
    hour = self.hour,
    rects = rects(self.panel, self.scale)
  }
end

-- the panel's own event gets only the events that ui did not take, such as a key while no element has the keys; it counts those keys
function Controls:event(event)
  if event.type == "keyDown" then
    self.untaken += 1
  end
end

-- ui.panelType completes the type with ui's part: its draw shows what view gives, and its events go to ui, which calls the callbacks of the
-- elements they reach; Up and Down choose a list's or the tree's next item and the one before, and Right and Left open and close the tree's chosen
-- node
-- the plugin's own icon: a grid of characters, # a covered cell and . an empty one, which ui draws in one colour at any size
ui.registerIcon("button.ring", [[
  ..####..
  .#....#.
  #......#
  #......#
  #......#
  #......#
  .#....#.
  ..####..
]])

-- and one in SVG, a square viewBox in currentColor, which ui draws smooth at any size in the element's colour
ui.registerIcon("button.dot", [[<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 16 16"><circle cx="8" cy="8" r="5" fill="currentColor"/></svg>]])

ecs.panel.registerType(ui.panelType({
  name = "panel",
  title = "Controls",

  create = Controls.create,

  view = Controls.view,

  event = Controls.event,

  testState = Controls.testState,
}))

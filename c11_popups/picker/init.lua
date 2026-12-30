-- A panel whose colour a right-click menu chooses. The menu is a popup: it draws itself and gets its own events. Its row More opens a
-- submenu, a popup opened from the menu's popup, beside it. The title bar's field Find a colour, or Ctrl+F, opens a finder below the field:
-- a popup that takes typed text, and shows the colours whose names hold it. The menu Colour of the title bar, which the preset names, holds
-- the plugin's items: a submenu made each time it opens, the finder, a colour picked from the screen, and a reset that is dimmed while it has
-- nothing to do.

local ecs = require("ecs")

local draw = require("draw") -- the functions of a plugin the manifest depends on

local CHOICES = { { "Red", "#BF616A" }, { "Green", "#A3BE8C" }, { "Blue", "#5E81AC" }, { "Yellow", "#EBCB8B" }, { "More" } }
local MORE = { { "Orange", "#D08770" }, { "Purple", "#B48EAD" } } -- the submenu of the row More
local ROW, WIDTH = 28, 160 -- in layout units

-- a row under a position of a menu's surface, or nil
local function rowAt(rows, y, scale)
  local row = math.floor(y / scale / ROW) + 1
  return rows[row] and row or nil
end

-- opens a menu of rows: from the panel, at a point of it, or from another menu, beside it at the top of a row; a row with a colour
-- chooses it, a row without one opens the submenu MORE, and closed runs when the menu closes
local function openMenu(picker, rows, opener, anchor, closed)
  local hover = nil
  local menu, more

  local function openMore(row)
    if not more then
      -- a popup opened from the menu shows beside it, with its top at the anchor's, and closes with it
      more = openMenu(picker, MORE, menu, { x = 0, y = (row - 1) * ROW * picker.scale, height = 0 }, function()
        more = nil
      end)
    end
  end

  local function closeMore()
    if more then
      more:close()
      more = nil
    end
  end

  -- the anchor is in the opener's surface pixels; from a panel the menu opens below it, or above it near the bottom
  menu = opener:openPopup({
    type = "menu", -- a menu takes the keys while it is open, and Escape closes the newest one
    anchor = anchor,
    width = WIDTH,
    height = ROW * #rows,

    -- the surface is the popup's own; what draw leaves out is transparent
    draw = function(surface)
      local items = {}

      for i, row in ipairs(rows) do
        items[i] = { label = row[1], enabled = true, chosen = i == hover }
      end

      menu:setItems(items) -- the rows it shows, which a test reads with test.menu
      draw.fill(surface, 0, 0, WIDTH, ROW * #rows, "overlay")

      for i, row in ipairs(rows) do
        if i == hover then
          draw.fill(surface, 0, (i - 1) * ROW, WIDTH, ROW, "selected")
        end

        if row[2] then
          draw.fill(surface, 8, (i - 1) * ROW + 8, 12, 12, row[2])
        else
          draw.text(surface, draw.font("ui"), ">", WIDTH - 20, (i - 1) * ROW + 5, 15, "textDim")
        end

        draw.text(surface, draw.font("ui"), row[1], 28, (i - 1) * ROW + 5, 15, "text")
      end
    end,

    -- positions are in the popup's surface pixels
    event = function(event)
      local row = event.y and rowAt(rows, event.y, picker.scale)

      if event.type == "pointerMove" and row ~= hover then
        hover = row
        menu:redraw()

        -- pointing at More opens its submenu, and pointing at another row closes it
        if row and not rows[row][2] then
          openMore(row)
        elseif row then
          closeMore()
        end
      elseif event.type == "pointerUp" and row and rows[row][2] then
        picker.color = rows[row][2]
        picker.panel:redraw()
        picker.menu:close() -- the first menu, which closes its submenu first; closed runs after this callback returns
      elseif event.type == "keyDown" and (event.key == "Up" or event.key == "Down") then
        local step = event.key == "Up" and -1 or 1
        hover = ((hover or (step > 0 and 0 or #rows + 1)) + step - 1) % #rows + 1
        menu:redraw()
      elseif event.type == "keyDown" and (event.key == "Right" or event.key == "Return") and hover and not rows[hover][2] then
        openMore(hover)
      elseif event.type == "keyDown" and event.key == "Return" and hover then
        picker.color = rows[hover][2]
        picker.panel:redraw()
        picker.menu:close()
      elseif event.type == "keyDown" and event.key == "Left" and opener ~= picker.panel then
        menu:close() -- a submenu closes, and its menu takes the keys again
      end
    end,

    closed = closed,
  })

  return menu
end

-- every colour that the finder finds, by its name; Delete in it takes one out
local COLORS = {}

for _, rows in ipairs({ CHOICES, MORE }) do
  for _, row in ipairs(rows) do
    if row[2] then
      COLORS[#COLORS + 1] = row
    end
  end
end

-- the finder's width, and its rows: the typed text, then the colours found
local FIND_WIDTH = 220

-- opens the finder below the title bar's field Find a colour, or at the panel's corner when the title bar does not show it: a menu that
-- takes typed text, which shows the colours whose names hold it; Up and Down choose one, Return or a click takes it, Delete forgets it, after
-- asking, and Backspace takes a character off
local function openFinder(picker)
  local query, chosen = "", 1
  local finder ---@type ecs.Popup the finder, which its functions use once it is open
  -- where the field is, from the panel's corner, so the finder opens below it
  local field = picker.panel:findTitleButton("picker.find")
  local found = {}

  local function find()
    found = {}

    for _, row in ipairs(COLORS) do
      if row[1]:lower():find(query:lower(), 1, true) then
        found[#found + 1] = row
      end
    end

    chosen = math.min(chosen, math.max(#found, 1))
    finder:setSize(FIND_WIDTH, ROW * (#found + 1))
    finder:redraw()
  end

  local function take(row)
    if row then
      picker.color = row[2]
      picker.panel:redraw()
      finder:close()
    end
  end

  -- the finder stays open while it asks: the core hides it, so it does not cover the question, and shows it again after the answer
  local function forget(row)
    if row and ecs.dialog.showMessage("Forget a colour", ("Take %s out of the finder?"):format(row[1]), { "Forget", "Keep" }) == 1 then
      for i, color in ipairs(COLORS) do
        if color == row then
          table.remove(COLORS, i)
          break
        end
      end

      find()
    end
  end

  finder = picker.panel:openPopup({
    type = "menu",
    anchor = field and { x = field.x, y = field.y, height = field.height } or { x = 0, y = 0, height = 0 },
    width = FIND_WIDTH,
    height = ROW * (#COLORS + 1),

    draw = function(surface)
      local items = {}

      for i, row in ipairs(found) do
        items[i] = { label = row[1], chosen = i == chosen }
      end

      finder:setItems(items)
      draw.fill(surface, 0, 0, FIND_WIDTH, ROW * (#found + 1), "overlay")
      draw.text(surface, draw.font("ui"), query .. "|", 8, 5, 15, "text")

      for i, row in ipairs(found) do
        local y = i * ROW

        if i == chosen then
          draw.fill(surface, 0, y, FIND_WIDTH, ROW, "selected")
        end

        draw.fill(surface, 8, y + 8, 12, 12, row[2])
        draw.text(surface, draw.font("ui"), row[1], 28, y + 5, 15, "text")
      end
    end,

    event = function(event)
      if event.type == "text" then
        query = query .. event.text
        find()
      elseif event.type == "keyDown" and event.key == "Backspace" then
        -- a character is a byte that does not continue one
        query = query:gsub("[%z\1-\127\194-\244][\128-\191]*$", "")
        find()
      elseif event.type == "keyDown" and (event.key == "Up" or event.key == "Down") and #found > 0 then
        chosen = (chosen + (event.key == "Up" and -2 or 0)) % #found + 1
        finder:redraw()
      elseif event.type == "keyDown" and event.key == "Return" then
        take(found[chosen])
      elseif event.type == "keyDown" and event.key == "Delete" then
        forget(found[chosen])
      elseif event.type == "pointerUp" then
        take(found[math.floor(event.y / picker.scale / ROW)])
      end
    end,

    closed = function()
      picker.finder = nil
    end,
  })

  if finder then
    -- the text cursor is at the end of the typed text, where the input method shows its window
    finder:setTextInput(true, 8 * picker.scale, 0, 1, ROW * picker.scale)
    find()
  end

  return finder
end

-- the pickers, so the finder opens for the one that has the focus, or the first
local pickers = {}
local FIRST = "#4C566A" -- a new picker's colour

-- the picker that the title bar's menus act on: the focused one, or the first
local function current()
  local focus = ecs.layout.getFocus()
  return focus and pickers[focus.id] or select(2, next(pickers))
end

ecs.service.register({
  find = {
    sig = "void()",
    doc = "Find a colour by its name",
    fn = function()
      local focus = ecs.layout.getFocus()
      local picker = focus and pickers[focus.id] or select(2, next(pickers))

      if picker and not picker.finder then
        picker.finder = openFinder(picker)
      end
    end,
  },
  pick = {
    sig = "void()",
    doc = "Pick a colour from the screen",
    fn = function()
      local picker = current()

      if not picker then
        return
      end

      -- the answer comes with the user's next click, or as nil when they cancel; the panel may be closed by then
      local shown, message = ecs.dialog.pickColor(function(color)
        if color and pickers[picker.panel.id] == picker then
          picker.color = color
          picker.panel:redraw()
        end
      end)

      if not shown then
        ecs.log.warn(message or "Cannot pick a colour.")
      end
    end,
  },
  reset = {
    sig = "void()",
    doc = "Reset the colour",
    fn = function()
      local picker = current()

      if picker then
        picker.color = FIRST
        picker.panel:redraw()
      end
    end,
  },
  addButtons = {
    sig = "void(int count)",
    doc = "Add a field Find and buttons named by their numbers to the right of the title bar, as a test does to fill the title bar",
    fn = function(count)
      ecs.menu.add("ecs.titleBar", { "picker.find", label = "Find", side = "right", look = "field", order = 10 })

      for i = 1, count do
        ecs.menu.add("ecs.titleBar", { "picker.find", label = tostring(i), side = "right", order = 10 + i })
      end
    end,
  },
})

-- a button at the right of the title bar, drawn as a field with its keys; a click opens the finder below it; the items of ecs.titleBar are
-- the title bar's buttons, in their order
ecs.menu.add("ecs.titleBar", { "picker.find", label = "Find a colour", side = "right", look = "field", width = 200 })

-- the menu Colour: an item of entries is a submenu made each time the menu opens, and each of its entries runs its onClick; groups are set
-- apart by lines, and come in the order of the lowest order in each
ecs.menu.add("Colour", {
  label = "Choose", group = "choose", order = 10,
  entries = function()
    local picker, entries = current(), {}

    for _, choice in ipairs({ CHOICES[1], CHOICES[2], CHOICES[3], CHOICES[4], MORE[1], MORE[2] }) do
      entries[#entries + 1] = {
        label = choice[1],
        checked = picker and picker.color == choice[2],
        onClick = function()
          local chosen = current()

          if chosen then
            chosen.color = choice[2]
            chosen.panel:redraw()
          end
        end,
      }
    end

    return entries
  end,
})
ecs.menu.add("Colour", { "picker.find", label = "Find…", group = "choose", order = 20 })
ecs.menu.add("Colour", { "picker.pick", label = "Pick from the screen", group = "choose", order = 30 })

-- a label and the state of the entry come from functions, asked each time the menu opens
ecs.menu.add("Colour", {
  "picker.reset", group = "reset", order = 40,
  label = function()
    local picker = current()
    return picker and picker.color ~= FIRST and "Reset to grey" or "Reset"
  end,
  enabled = function()
    local picker = current()
    return picker ~= nil and picker.color ~= FIRST or "The colour is grey already."
  end,
})

-- a panel type's menu, a right click on its tab, shows its own items after the core's
ecs.menu.add("picker.panel", { "picker.reset" })

-- each panel's state is an object of Picker, whose functions are methods
local Picker = {}
Picker.__index = Picker

function Picker.create(panel, saved)
  local picker = setmetatable({ panel = panel, color = saved and saved.color or FIRST, scale = 1 }, Picker)
  pickers[panel.id] = picker
  return picker
end

function Picker:draw(surface)
  self.scale = surface.scale
  surface:fill(0, 0, surface.width, surface.height, self.color)
  draw.text(surface, draw.font("ui"), "Right-click to choose a colour", 24, 24, 18, "text")
end

function Picker:event(event)
  if event.type == "pointerDown" and event.button == 3 then
    -- at most one menu is open
    if self.menu then
      self.menu:close()
    end

    local menu
    menu = openMenu(self, CHOICES, self.panel, { x = event.x, y = event.y, height = 0 }, function()
      self.menu = self.menu ~= menu and self.menu or nil
    end)
    self.menu = menu
  end
end

function Picker:saveState()
  return { color = self.color }
end

ecs.panel.registerType({
  name = "panel",
  title = "Picker",
  stateVersion = 1,

  create = Picker.create,

  draw = Picker.draw,

  event = Picker.event,

  saveState = Picker.saveState,

  destroy = function(picker)
    pickers[picker.panel.id] = nil
  end,
})

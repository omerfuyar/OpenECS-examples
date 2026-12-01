-- A panel whose colour a right-click menu chooses. The menu is a popup: it draws itself and gets its own events. Its row More opens a
-- submenu, a popup opened from the menu's popup, beside it.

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

-- each panel's state is an object of Picker, whose functions are methods
local Picker = {}
Picker.__index = Picker

function Picker.create(panel, saved)
  return setmetatable({ panel = panel, color = saved and saved.color or "#4C566A", scale = 1 }, Picker)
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
})

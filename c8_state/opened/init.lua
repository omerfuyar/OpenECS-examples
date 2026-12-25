-- The tools that were opened, the last one first: Open starts one in place of this tool, and × forgets that it was opened. OpenECS keeps when each
-- preset's tool was opened last, wherever its file is, so a tool can offer the others as the launcher does (OpenECS DESIGN 13.7).

local ecs = require("ecs")
local ui = require("ui")

local STYLES = ui.styles()

local why -- why the last one was not opened or forgotten, or nil

-- the presets that were opened, out of all that OpenECS knows
local function readOpened()
  local opened = {}

  for _, preset in ipairs(ecs.session.listPresets()) do
    if preset.lastUsed then
      opened[#opened + 1] = preset
    end
  end

  table.sort(opened, function(a, b)
    return a.lastUsed > b.lastUsed
  end)

  return opened
end

ecs.panel.registerType(ui.panelType({
  name = "panel",
  title = "Opened in Lua",
  create = function(panel) return { panel = panel } end,
  view = function()
    local rows = {}

    for _, preset in ipairs(readOpened()) do
      rows[#rows + 1] = ui.property(preset.appName, { id = "row:" .. preset.name, tooltip = preset.path }, {
        ui.button("Open", {
          id = "open:" .. preset.name,
          onClick = function()
            _, why = ecs.session.openPreset(preset.path)
            ui.redraw()
          end,
        }),
        ui.button("×", {
          id = "forget:" .. preset.name,
          tooltip = "Forget it",
          onClick = function()
            _, why = ecs.session.forgetPreset(preset.path)
            ui.redraw()
          end,
        }),
      })
    end

    return ui.column({ style = STYLES.view }, {
      ui.column({ gap = 4 }, rows),
      ui.text(why or (#rows == 0 and "No tool was opened." or ""), { wrap = true, color = "textDim" }),
    })
  end,

  -- for a test: the presets of the rows, each with where its × is
  testState = function(state)
    local rows = {}

    for i, preset in ipairs(readOpened()) do
      rows[i] = { name = preset.name, forget = ui.rect(state.panel, "forget:" .. preset.name) }
    end

    return { rows = rows, why = why }
  end,
}))

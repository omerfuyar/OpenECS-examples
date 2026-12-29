-- Mistakes in what a plugin gives the core. Each is a misuse, a bug of the plugin: the core says what is wrong with it, in the log, and stops the
-- code with an error at its line. A plugin does not catch that error, as it is there to be fixed; this one does, with pcall, to make every mistake at
-- once. Once the callback returns, the core disables the plugin all the same, and its panel shows why.

local ecs = require("ecs")
local clumsy_c = require("clumsy_c")

---@diagnostic disable: assign-type-mismatch, missing-fields, param-type-mismatch -- an editor with LuaLS finds these mistakes as they are typed

ecs.setting.declare({ name = "grid", type = "bool", description = "Nothing reads it; it is there for the second one of its name", default = true })

local panel ---@type ecs.Panel the plugin's panel, which shows what the core says once the plugin is disabled

ecs.panel.registerType({
  name = "view",
  title = "Clumsy in Lua",
  create = function(created)
    panel = created
  end,
  draw = function(_, surface)
    surface:fill(0, 0, surface.width, surface.height, "accent")
  end,
})

-- an error in a panel's callback is no misuse: the panel fails alone, and the plugin goes on. The card in its place shows the error, with a button that
-- restarts the panel from the state it saved last. What the panel asked for goes with it, such as the pointer that it locked, so the user can press that button
ecs.panel.registerType({
  name = "glass",
  title = "Glass",
  create = function(created)
    return created
  end,
  event = function(glass, event)
    if event.type == "pointerDown" then
      glass:lockPointer()
      error("the glass breaks at a touch")
    end
  end,
  draw = function(_, surface)
    surface:fill(0, 0, surface.width, surface.height, "info")
  end,
})

-- each mistake in a function of its own, as an error at the first would keep the others from running
local MISTAKES = {
  -- a field that must be there, a text that is not one of the field's, and fields of another type
  function() ecs.panel.registerType({ title = "Chart" }) end,
  function() ecs.panel.registerType({ name = "chart", surface = "GPU" }) end,
  function() ecs.panel.registerType({ name = "chart", draw = "draw" }) end,
  function() ecs.panel.registerType({ name = "chart", redrawOn = { "files.changed", 5 } }) end,
  function() ecs.panel.registerType({ name = "chart", stateVersion = -1 }) end,
  function() ecs.menu.add("File", { "clumsy.makeMistakes", side = "left" }) end,
  function() ecs.menu.add("File", { "clumsy.makeMistakes", label = 5 }) end,
  function() ecs.service.register({ move = { sig = "void()" } }) end,
  -- functions offered outside the tool, where nobody has a panel, or knows what a text without a name is
  function() ecs.service.register({ close = { sig = "void(handle<ecs.panel> panel)", fn = function() end, outside = true } }) end,
  function() ecs.service.register({ write = { sig = "void(string)", fn = function() end, outside = true } }) end,
  function() ecs.service.register({ copy = { sig = "void(string path, string path)", fn = function() end, outside = true } }) end,
  function() ecs.worker.start({ file = 5 }) end,
  function() ecs.dialog.show({ filters = { { name = "Images" } } }, function() end) end,
  function() ecs.dialog.showMessage("Mistakes", "Make another?", { "Yes", 2 }) end,
  -- a menu's entries and a popup, which the plugin's panel opens
  function() panel:openMenu({ { label = "Edit", entries = { { label = "Cut", onClick = "cut" } } } }) end,
  function() panel:openMenu({ "Cut" }) end,
  function() panel:openPopup({ type = "window", width = 200, height = 100, draw = function() end }) end,
  function() panel:openPopup({ width = "wide", height = 100, draw = function() end }) end,
  function() panel:openPopup({ width = 200, height = 100 }) end,
  -- a setting of a type that is none, a choice of nothing, and a second setting of a name
  function() ecs.setting.declare({ name = "color", type = "colour" }) end,
  function() ecs.setting.declare({ name = "look", type = "choice" }) end,
  function() ecs.setting.declare({ name = "grid", type = "bool" }) end,
  -- numbers that no workspace can have
  function() ecs.workspace.switch(11) end,
  function() ecs.workspace.getName(0) end,
}

ecs.service.register({
  makeMistakes = {
    sig = "void()",
    doc = "Make every mistake, which disables the plugin",
    fn = function()
      for number, mistake in ipairs(MISTAKES) do
        if pcall(mistake) then
          ecs.log.error(("The core takes mistake %d for nothing."):format(number))
        end
      end
    end,
  },
  openBroken = {
    sig = "bool()",
    doc = "Open a panel of the C plugin that makes a mistake as it opens\n@return Whether the panel is there",
    fn = function()
      local opened = clumsy_c.openBroken()
      return opened -- the panel's mistake is its own, so this code goes on
    end,
  },
  -- the C plugin calls the function later, in a timer of its own
  hearLater = {
    sig = "void()",
    doc = "Give the C plugin a function that makes a mistake, which disables this plugin",
    fn = function()
      clumsy_c.tellLater(function()
        ecs.workspace.switch(13)
      end)
    end,
  },
  -- a failure is not a mistake, as no plugin can know what the clipboard holds, or whether the user works in its panel: the call gives nil and why, and the plugin goes on
  readClipboard = {
    sig = "string()",
    doc = "Read a drawing from the clipboard, and say in the log why there is none\n@return The drawing, or why there is none",
    fn = function()
      local drawing, reason = ecs.clipboard.getData("application/x-clumsy-drawing")
      if not drawing then
        ecs.log.warn(("No drawing is pasted: %s."):format(reason))
      end
      return drawing or reason
    end,
  },
  lockPointer = {
    sig = "string()",
    doc = "Lock the pointer to the plugin's panel, and give it back\n@return Why it cannot be locked, or an empty text",
    fn = function()
      local locked, reason = panel:lockPointer()
      panel:unlockPointer()
      return locked and "" or reason
    end,
  },
})

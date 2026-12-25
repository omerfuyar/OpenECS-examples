-- What would show something gives nothing and why without windows, as it does when it fails for another reason (OpenECS DESIGN 13.6). So a plugin that
-- takes the failure works in both runs, and asks ecs.app.isHeadless only for what it does in place of a window. The log has a warning of each.

local ecs = require("ecs")

ecs.panel.registerType({
  name = "panel",
  title = "Asks",
  create = function() return {} end,
  draw = function() end,
})

-- writes the last value of a call, which says why it gave nothing
local function write(...)
  io.write(("lua: %s\n"):format((select(select("#", ...), ...))))
end

-- the plugins start before the tool has its panels, so the first timer asks, which runs once the tool has started
ecs.timer.start(0, false, function()
  if not ecs.app.isHeadless() then
    return
  end

  write(ecs.layout.open("asks.panel"))
  write(ecs.dialog.show({ type = "openFile" }, function() end))
  write(ecs.dialog.showMessage("Asks", "Go on?", { "Yes", "No" }))
  write(ecs.session.save("asks.session.lua"))
  write(ecs.session.openPreset("launcher"))

  -- without a workspace there is nothing to list, and nothing to switch to
  ecs.workspace.switch(2)
  write(#ecs.workspace.list())
  ecs.app.quit()
end)

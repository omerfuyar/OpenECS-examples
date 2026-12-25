-- the to-do list in Lua, called from outside as checks.lua says, and through the form that remote makes of what the list offers
local checks = dofile(debug.getinfo(1, "S").source:match("^@(.*[/\\])") .. "checks.lua")

return {
  preset = "preset.lua",
  run = function(test)
    checks(test, "tasks", "remote")

    -- the form of add: its text, its toggle and its button, whose call answers below it
    local panel = test.rect(2)

    local function press(id)
      local rect = assert(test.panel(2).test.rects[id], id)
      test.click(panel.x + rect.x + rect.width / 2, panel.y + rect.y + rect.height / 2)
    end

    press("tasks.add.text")
    test.text("Call the plumber")
    press("tasks.add.urgent")
    press("tasks.add:call")
    test.match(test.panel(2).test.answers["tasks.add"], { kind = "done", text = "3" }, "the form's answer")
    test.match(test.call("tasks.list")[3], { number = 3, text = "Call the plumber", urgent = true }, "the task that the form added")
  end,
}

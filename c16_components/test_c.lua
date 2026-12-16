-- the counters in C, on workspace 2, pass the checks of the counters in Lua: UI_SCOPE and UI_SAVED_STATE describe the same ids and keep the same
-- state, which the panel copies at each draw

local checks = dofile(debug.getinfo(1, "S").source:match("^@(.*[/\\])") .. "checks.lua")

return {
  preset = "preset.lua",
  run = function(test)
    test.call("ecs.workspace.switch2")

    -- a panel's own state is beside ui's once ui has something of it to save
    local function own(number)
      local all = test.session().workspaces[number].windows[1].panels[1].state
      return all.ui and all.own or all
    end

    -- the same elements have the same places in both panels, before anything is clicked
    test.waitUntil(function() return own(2).rects and own(2).rects.second end, 2, "the C panel's first show")
    test.match(own(1).rects.second ~= nil, true, "the Lua panel's places")
    test.match(own(2).rects, own(1).rects, "the elements' places in C and in Lua")
    checks(test, 2, function(name)
      return own(2).counts[name]
    end)

    -- the saved state holds each counter's bytes, by the scope and the key, as Lua's holds its tables
    local ui = test.session().workspaces[2].windows[1].panels[1].state.ui
    test.match({ type(ui.states["first.count"]), #ui.states["first.count"] }, { "string", 4 }, "a C state is saved as its bytes")
  end,
}

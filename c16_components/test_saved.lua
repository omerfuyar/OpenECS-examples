-- a panel that opens from a session gets ui's part of its saved state back: the counters' states that persist and the closed sections, in
-- Lua and in C
return {
  session = "saved/counted.lua",
  run = function(test)
    local function state(number)
      local all = test.session().workspaces[number].windows[1].panels[1].state
      return all.ui and all.own or all
    end

    local panel = test.rect(1)
    local function at(id)
      local rect = state(1).rects[id]
      return panel.x + rect.x + rect.width / 2, panel.y + rect.y + rect.height / 2
    end

    test.match(state(1).rects["first.add"], nil, "the first section is closed, as it was saved")
    test.click(at("first.card:heading"))
    test.click(at("first.add"))
    test.match(test.session().workspaces[1].windows[1].panels[1].state.ui.states["first.count"].value, 6, "the Lua counter goes on from its saved number")

    test.call("ecs.workspace.switch2")
    test.waitUntil(function() return state(2).rects and state(2).rects.second end, 2, "the C panel's first show")
    test.match(state(2).counts.first, 7, "the C counter's bytes are given back")
  end,
}

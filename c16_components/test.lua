-- the counters in Lua, on workspace 1, pass the checks that the C plugin passes too; then what only Lua's counters show: a section's body that
-- is a function is not built while the section is closed, ui.state's onUnmount runs when a counter goes, and persist saves the state with the
-- panel

local checks = dofile(debug.getinfo(1, "S").source:match("^@(.*[/\\])") .. "checks.lua")

return {
  preset = "preset.lua",
  run = function(test)
    local panel = test.rect(1)

    -- what the session keeps of the panel, ui's part alone, as the panel saves nothing of its own, and what a test reads of it
    local function saved()
      return test.session().workspaces[1].windows[1].panels[1].state or {}
    end

    local function state()
      return test.panel(1).test
    end

    local function at(id)
      local rect = state().rects[id]
      return panel.x + rect.x + rect.width / 2, panel.y + rect.y + rect.height / 2
    end

    -- ui.state with persist puts each counter's state in ui's part of the saved state, by the scope and the key
    checks(test, 1, function(name)
      local states = saved().ui and saved().ui.states or {}
      return states[name .. ".count"] and states[name .. ".count"].value or 0
    end)
    test.match(state().unmounted, { "second" }, "onUnmount runs when the second counter goes")

    -- a closed section builds nothing: its body function is called again only once it opens
    test.click(at("first.card:heading"))
    test.match(state().rects["first.add"], nil, "the first counter is closed")
    local built = state().built.first
    test.click(at("locked"))
    test.click(at("locked"))
    test.match(state().built.first, built, "a closed section's body is not built")
    test.click(at("first.card:heading"))
    test.match(state().built.first > built, true, "an opened section builds its body")
    test.match(saved().ui.states["first.count"].value, 2, "the first counter kept its number while closed")
  end,
}

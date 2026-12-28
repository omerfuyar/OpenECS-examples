-- a session whose preset added panels since it was saved takes them, each beside its neighbour in the preset, and keeps the user's layout; a panel that
-- the preset had then, which the user closed, stays closed; a workspace that the preset added comes after the session's, and no new panel takes the
-- number of one that the session has (OpenECS DESIGN 13.5)
return {
  session = "saved/merged.lua",
  run = function(test)
    local session = test.session()
    local main = session.workspaces[1].windows[1]

    -- the launcher went as a tab beside the marks of its group; the panel list, alone in its group in the preset, came as that group beside the
    -- group of the marks before it, as the session's split goes the same way as the preset's
    local function types(group)
      local list = {}
      for i, panel in ipairs(group.panels) do
        list[i] = panel.type
      end
      return list
    end
    test.match({ main.split, main[1].locked, #main }, { "horizontal", true, 3 }, "the user's layout, with the new group")
    test.match({ types(main[1]), types(main[2]), types(main[3]) }, { { "marks.panel", "launcher.list" }, { "panels.list" }, { "marks.panel" } },
      "the panels that the preset added, beside the marks")
    test.match(main[1].panels[1].state, { dots = { 10, 10 } }, "the user's dots")

    -- the user's panels keep their numbers, and the new ones, though the first stands before the second mark, take numbers of their own
    test.match({ main[1].panels[1].id, main[3].panels[1].id }, { 1, 2 }, "the marks' numbers")
    local numbers = {}
    for i, panel in ipairs(test.panels()) do
      numbers[i] = panel.id
    end
    table.sort(numbers)
    test.match(numbers, { 1, 2, 3, 4, 5 }, "every panel's number, each of one panel")

    -- the plugin list, which the user closed, stays closed, and Extra comes after Main
    test.match({ #session.workspaces, session.workspaces[2].name }, { 2, "Extra" }, "the workspace that the preset added")

    -- the session saves the preset's panels now, so the next start adds only what the preset adds after this one
    test.match(session.presetPanels.Main, { ["marks.panel"] = 2, ["launcher.list"] = 1, ["plugins.list"] = 1, ["panels.list"] = 1 }, "the preset's panels")
    test.match(session.presetPanels.Extra, { ["marks.panel"] = 1 }, "the new workspace's panels")
  end,
}

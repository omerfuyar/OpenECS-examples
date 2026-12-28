-- a session whose file names a panel's number twice, as one changed by hand: the first panel of the number keeps it, with the focus that names it, and
-- the second gets a new one (OpenECS DESIGN 13.2)
return {
  session = "saved/twice.lua",
  run = function(test)
    local workspace = test.session().workspaces[1]
    local group = workspace.windows[1]
    test.match({ group.panels[1].id, group.panels[1].state }, { 4, { dots = { 10, 10 } } }, "the first panel of the number")
    test.match({ group.panels[2].id, group.panels[2].state }, { 5, { dots = { 20, 20 } } }, "the second panel, with a new number")
    test.match(workspace.focus, 4, "the panel with the focus")
  end,
}

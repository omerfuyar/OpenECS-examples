-- the tally in Lua: its changes are records of the history plugin; the History panel lists them, a click on one goes to it, its Clear
-- removes them, and an undo that fails clears the history

local checks = dofile(debug.getinfo(1, "S").source:match("^@(.*[/\\])") .. "checks.lua")

return {
  preset = "preset.lua",
  run = function(test)
    checks(test, 1, "tally")

    -- the History panel shows the history of the panel that had the focus, the newest record first, and a click on its last row, the state
    -- before every record, undoes them all
    local list = test.panel(2).test
    test.match(list.shown, "tally", "the History panel follows the focused panel")
    test.match(list.rows[#list.rows], "Before every change", "the state before every record is the last row")
    local box = test.rect(2)
    test.click(box.x + list.before.x + 20, box.y + list.before.y + list.before.height / 2)
    local tally = test.panel(1).test
    test.match({ tally.level, tally.history.position }, { 0.5, 0 }, "a click on the last row undoes every record")

    -- Clear in the History panel's bar asks, then removes every record of the history it shows
    list = test.panel(2).test
    local function clear(key)
      test.click(box.x + list.clear.x + list.clear.width / 2, box.y + list.clear.y + list.clear.height / 2)
      test.waitUntil(function() return test.dialog() ~= nil end, 5, "Clear's question")
      test.match(test.dialog(), { title = "Clear the history", message = "Forget the change in tally?\nIt cannot be undone or redone after this.",
        buttons = { "Clear", "Cancel" } }, "Clear's question")
      test.key(key)
    end
    clear("Escape")
    test.match(#test.panel(1).test.history.records, 1, "Cancel keeps the record")
    clear("Return")
    test.match({ #test.panel(1).test.history.records, test.panel(2).test.rows }, { 0, { "Before every change" } }, "Clear removes every record")

    -- a change whose undo fails is reported, and the history is cleared, as its records may no longer match the panel's values
    local rect = tally.rects["break"]
    local panel = test.rect(1)
    test.click(panel.x + rect.x + rect.width / 2, panel.y + rect.y + rect.height / 2)
    test.key("Ctrl+Z")
    test.match(#test.panel(1).test.history.records, 0, "a failed undo clears the history")
  end,
}

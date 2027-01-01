-- the tool's default history: Ctrl+Z and Ctrl+Y act on it in a panel without one of its own, a panel's own history wins over it, and the
-- History panel follows the focus to it; nil and closing it take it away, and history opens its own for the changes that come then. tally_c
-- makes its history the default from C, and the note's buttons call useDefault from Lua

return {
  preset = "preset_default.lua",
  run = function(test)
    local function add(number)
      local box, rect = test.rect(number), test.panel(number).test.rects.add
      test.click(box.x + rect.x + rect.width / 2, box.y + rect.y + rect.height / 2)
    end

    -- a click on the note, below its buttons, or on one of them
    local function note(button)
      local box = test.rect(3)
      local rect = button and test.panel(3).test.rects[button]

      if rect then
        test.click(box.x + rect.x + rect.width / 2, box.y + rect.y + rect.height / 2)
      else
        test.click(box.x + box.width / 2, box.y + box.height - 8)
      end
    end

    local function counts()
      return { test.panel(1).test.count, test.panel(2).test.count }
    end

    -- the C tally made its history the default: the keys act on it in the note, which keeps none, and the History panel follows to it
    add(2)
    add(1)
    note()
    test.match(test.panel(4).test.shown, "tally_c", "the History panel follows the focus to the default history")
    test.key("Ctrl+Z")
    test.match(counts(), { 1, 0 }, "Ctrl+Z in a panel without a history undoes the default one")
    test.key("Ctrl+Y")
    test.match(counts(), { 1, 1 }, "Ctrl+Y redoes it")

    -- each row shows its record's tags after its label, the newest record first
    local list = test.panel(4).test
    test.match({ list.first, list.rows }, { 1, { "Add 1    count", "Before every change" } }, "a row shows its record's tags")

    -- a panel's own history wins over the default one
    add(1)
    test.key("Ctrl+Z")
    test.match(counts(), { 1, 1 }, "Ctrl+Z in a tally undoes its own history")
    test.key("Ctrl+Z")
    test.match(counts(), { 0, 1 }, "and only its own")

    -- a Lua plugin names the default as C does, and nil takes it away
    note("tally")
    test.match(test.panel(4).test.shown, "tally", "the History panel follows to the new default")
    test.key("Ctrl+Y")
    test.match(counts(), { 1, 1 }, "Ctrl+Y in the note redoes the new default")
    note("none")
    test.key("Ctrl+Z")
    test.match(counts(), { 1, 1 }, "without a default, Ctrl+Z in the note does nothing")

    -- closing the default history takes it away too
    local scratch = test.call("history.open", "scratch")
    local value = 0
    test.call("history.change", scratch, "Set", "", 0, 1, function(new) value = new end, nil)
    test.call("history.useDefault", scratch)
    test.key("Ctrl+Z")
    test.match(value, 0, "Ctrl+Z in the note undoes the scratch history")
    test.key("Ctrl+Y")
    test.call("history.close", scratch)
    test.key("Ctrl+Z")
    test.match({ value, counts() }, { 1, { 1, 1 } }, "after the default history closes, Ctrl+Z in the note does nothing")

    -- useDefault takes its history as handle<history.history>?, so a generic call, through the C API, takes nil too
    test.call("history.useDefault", test.call("history.open", "tally_c"))
    test.key("Ctrl+Z")
    test.match(counts(), { 1, 0 }, "the C tally's history is the default again")
    test.call("history.useDefault", nil)
    test.key("Ctrl+Z")
    test.match(#test.misuses(), 0, "nil through a generic call is no misuse")
    test.match(counts(), { 1, 0 }, "and takes the default away")

    -- while no plugin names a default history, history opens its own at the first change that needs it, and the History panel follows to it
    local function stars()
      return test.panel(3).test.stars
    end

    note("star")
    note("star")
    list = test.panel(4).test
    test.match({ stars(), list.shown, list.rows }, { 2, "tool", { "Star", "Star", "Before every change" } }, "the note's stars are in history's own")
    test.key("Ctrl+Z")
    test.match(stars(), 1, "Ctrl+Z in the note takes a star back")

    -- one that a plugin names wins over it, and history's own is there again, with its records, when that one is taken away
    note("tally")
    test.key("Ctrl+Z")
    test.match({ stars(), counts(), test.panel(4).test.shown }, { 1, { 0, 0 }, "tally" }, "the tally's history is the default")
    note("star")
    test.match(test.panel(1).test.history.records, { { label = "Star" } }, "a star goes into the default history of now")
    note("none")
    test.key("Ctrl+Y")
    test.match({ stars(), counts() }, { 2, { 0, 0 } }, "history's own again, whose undone star comes back")

    -- the stars go when the tally that recorded them is disabled, as nothing could undo them, and another's record between them stays
    value = 0
    local own = test.call("history.getDefault")
    test.call("history.change", own, "Set", "", 0, 1, function(new) value = new end, nil)
    note("star")
    test.match(test.call("history.state", own), { records = { { label = "Star" }, { label = "Star" }, { label = "Set" }, { label = "Star" } }, position = 4 },
      "the records of two")
    test.call("tally.leave")
    test.wait()
    test.match(test.call("history.state", own), { records = { { label = "Set" } }, position = 1 }, "the records without the tally")
    test.call("history.undoIn", own)
    test.match(value, 0, "the other's record is undone")
  end,
}

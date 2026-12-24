-- a character names the key that types it by itself on the user's keyboard, as in other programs; one that no key types by itself, as / on a
-- German keyboard, is the key at its place on a US keyboard. Keys show as the keyboard labels them, also after its layout changes
return {
  preset = "preset.lua",
  run = function(test)
    local function values()
      return { test.panel(1).title, test.panel(2).title }
    end
    -- the panel's menu, from the grip at the middle of its top edge
    local function back()
      local rect = test.rect(1)
      test.move(rect.x + rect.width / 2, rect.y + 4)
      test.click(rect.x + rect.width / 2, rect.y + 4, 3)
      local entries = test.menu()
      test.key("Escape")
      return entries[#entries]
    end

    -- on a US keyboard, / is a key of its own, and the key of - runs nothing
    test.key("Up")
    test.key("Ctrl+-")
    test.match(values(), { "Stepper (1)", "Stepper" }, "Ctrl+- on a US keyboard")
    test.key("Ctrl+/")
    test.match(values(), { "Stepper (0)", "Stepper" }, "Ctrl+/ on a US keyboard")
    test.match({ test.panel(1).test.hint, back() }, { "Ctrl+/ sets it back", { label = "Set back to 0", keys = "Ctrl+/" } }, "the key on a US keyboard")

    -- a German keyboard types - there, and needs Shift for /
    test.layout({ Y = "z", Z = "y", ["-"] = "ß", ["/"] = "-", [";"] = "ö" })
    test.match({ test.panel(1).test.hint, back() }, { "Ctrl+- sets it back", { label = "Set back to 0", keys = "Ctrl+-" } }, "the key on a German keyboard")
    test.key("Up")
    test.key("Ctrl+-")
    test.match(values(), { "Stepper (0)", "Stepper" }, "Ctrl+- on a German keyboard")
    test.key("Up")
    test.key("Alt+W")
    test.key("Z")
    test.match(values(), { "Stepper (0)", "Stepper (0)" }, "Z after the prefix, the key that types it")

    -- where two keys of the bindings are one on the keyboard, the binding whose character the key types wins: here Ctrl+0, which resets every
    -- stepper, over Ctrl+/, though that is the panel's own
    test.layout({ ["/"] = "0", ["0"] = "=" })
    test.key("Up")
    test.click(test.rect(2).x + 20, test.rect(2).y + 20)
    test.key("Up")
    test.match(values(), { "Stepper (1)", "Stepper (1)" })
    test.key("Ctrl+0")
    test.match({ values(), back().keys }, { { "Stepper (0)", "Stepper (0)" }, nil }, "the key that types 0")

    -- the system's layout again
    test.layout()
    test.match({ test.panel(1).test.hint, back().keys }, { "Ctrl+/ sets it back", "Ctrl+/" }, "the key on a US keyboard again")
  end,
}

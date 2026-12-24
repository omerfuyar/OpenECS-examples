-- bound keys step the focused stepper, Space comes to the panel itself, the preset's keys add and reset, and the plugins' keys for the whole
-- tool run, unless two plugins bind one; a click gives a panel the focus, or the pointer as it moves over it, as ecs.focus says
return {
  preset = "preset.lua",
  run = function(test)
    test.key("Up")
    test.key("Up")
    test.key("Down")
    test.match(test.panel(1), { title = "Stepper (1)" }, "after Up, Up and Down")

    local right = test.rect(2)
    test.click(right.x + 20, right.y + 20) -- a click gives the panel the focus
    test.key("Space")
    test.match(test.panel(2), { title = "Stepper (10)" }, "after Space")

    test.key("Shift+Up")
    test.match(test.panel(2), { title = "Stepper (11)" }, "after the preset's Shift+Up for the panel type, which wins over the plugin's")

    test.key("Shift+Down")
    test.key("Shift+Down")
    test.match(test.panel(2), { title = "Stepper (9)" }, "after the preset's Shift+Down for the plugin")

    test.key("Ctrl+0")
    test.match(test.panel(1), { title = "Stepper (0)" }, "after Ctrl+0")
    test.match(test.panel(2), { title = "Stepper (0)" }, "after Ctrl+0")

    test.key("Up")
    test.key("Alt+W")
    test.key("Z")
    test.match(test.panel(2), { title = "Stepper (0)" }, "after the preset's key after the prefix")

    -- the stepper's key for the whole tool; the two plugins' Ctrl+R runs neither, and the preset's Ctrl+Q runs the rival's
    test.key("Up")
    test.key("Ctrl+9")
    test.match(test.panel(2), { title = "Stepper (0)" }, "after the plugin's key for the whole tool")
    test.key("Up")
    test.key("Ctrl+R")
    test.match({ test.panel(2).title, test.call("rival.counted") }, { "Stepper (1)", 0 }, "a key that two plugins bind runs neither")
    test.key("Ctrl+Q")
    test.match({ test.panel(2).title, test.call("rival.counted") }, { "Stepper (1)", 1 }, "the preset's binding wins over the plugins'")

    -- the panel's menu shows the core's entries, then the type's own items under the plugin's name
    -- a panel alone in its group has no tab row, but a grip at the middle of its top edge, which shows while the pointer is near it
    local rect = test.rect(2)
    test.move(rect.x + rect.width / 2, rect.y + 4)
    test.click(rect.x + rect.width / 2, rect.y + 4, 3)
    local entries = test.menu()
    test.match({ entries[#entries - 3], entries[#entries - 2], entries[#entries - 1], entries[#entries] }, {
      { label = "stepper" }, { label = "Step up", keys = "Shift+Up" }, { label = "Step down", keys = "Shift+Down" }, { label = "Set back to 0", keys = "Ctrl+/" },
    }, "the type's items, with the keys that the preset gives them, and the plugin's own")
    test.key("Escape")

    -- the pointer over the other panel gives it no focus, until the setting says that it does
    local left = test.rect(1)
    test.move(left.x + 20, left.y + 60)
    test.key("Up")
    test.match({ test.panel(1).title, test.panel(2).title }, { "Stepper (0)", "Stepper (2)" }, "a key while the pointer is over the other panel")
    test.setSetting("ecs.focus", "hover")
    test.move(left.x + 30, left.y + 60)
    test.key("Up")
    test.match({ test.panel(1).title, test.panel(2).title }, { "Stepper (1)", "Stepper (2)" }, "a key after a move, with the focus that follows the pointer")
  end,
}

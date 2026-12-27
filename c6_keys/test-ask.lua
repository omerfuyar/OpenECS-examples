-- a panel asks for the next key press and gets it, whatever the key runs: the stepper's F1 waits for a key and says what it runs, and the rival asks
-- in C. The prefix and the bound keys do nothing then, for one press alone; a key that is held since before is no press, and a modifier alone neither
return {
  preset = "preset.lua",
  run = function(test)
    local function left()
      return test.panel(1)
    end
    -- presses keys one after another, and gives the left panel's number and what it says of the key that it asked for
    local function press(...)
      for _, key in ipairs({ ... }) do
        test.key(key)
      end
      return { left().title, left().test.answer }
    end

    -- the press goes to the panel, and the one after it runs its function again
    test.match(press("Up", "F1", "Ctrl+9"), { "Stepper (1)", "Ctrl+9 runs stepper.resetAll" }, "a key for the whole tool")
    test.match(press("Ctrl+9"), { "Stepper (0)", "Ctrl+9 runs stepper.resetAll" }, "the same key after it")
    test.match(press("Up", "F1", "Up"), { "Stepper (1)", "Up runs stepper.up" }, "the panel's own key")
    test.match(press("F1", "Space"), { "Stepper (1)", "Space runs nothing" }, "a key that runs nothing")
    test.match(press("Space"), { "Stepper (11)", "Space runs nothing" }, "and is the panel's afterwards")

    -- the prefix is a key as any other then, and the key after it runs nothing
    test.match(press("F1", "Alt+W", "Z"), { "Stepper (11)", "Alt+W runs nothing" }, "the prefix")
    test.match(left().test.key, "Z", "the key after it comes to the panel")
    test.match(press("Alt+W", "Z"), { "Stepper (0)", "Alt+W runs nothing" }, "the prefix, and the key after it, once nothing waits")

    -- the mouse's back and forward buttons are keys to bindings, so the panel gets them too
    test.match(press("F1", "MouseBack"), { "Stepper (0)", "MouseBack runs nothing" }, "the mouse's back button")
    test.match(press("F1", "Ctrl+MouseForward"), { "Stepper (0)", "Ctrl+MouseForward runs nothing" }, "its forward button, with Ctrl")

    -- a modifier alone is not the key, and F1, held since it asked, neither; the repeats of the key that the panel got do nothing
    test.keyEvent("F1", true, 1000)
    test.keyEvent("F1", true, 1500, true)
    test.keyEvent("Left Ctrl", true, 1600)
    test.match({ left().test.asks, left().title }, { true, "Stepper (0)" }, "the panel still waits")
    test.keyEvent("Left Ctrl", false, 1650)
    test.keyEvent("F1", false, 1700)
    test.keyEvent("Up", true, 2000)
    test.keyEvent("Up", true, 2500, true)
    test.keyEvent("Up", true, 2530, true)
    test.match({ left().test.answer, left().title }, { "Up runs stepper.up", "Stepper (0)" }, "a key that is held")
    test.keyEvent("Up", false, 2560)
    test.match(press("Up"), { "Stepper (1)", "Up runs stepper.up" }, "another press of it")

    -- so do the repeats of the prefix, and of the key after it
    test.key("Space")
    local held = left().test.key
    test.key("Alt+W")
    test.keyEvent("Z", true, 3000)
    test.keyEvent("Z", true, 3500, true)
    test.keyEvent("Z", false, 3530)
    test.match({ left().title, left().test.key }, { "Stepper (0)", held }, "the key after the prefix, held")

    -- a panel that lost the focus waits no more, also once it has it again
    local rects = { test.rect(1), test.rect(2) }
    test.key("F1")
    test.click(rects[2].x + 20, rects[2].y + 20)
    test.key("Up")
    test.click(rects[1].x + 20, rects[1].y + 20)
    test.key("Up")
    test.match({ test.panel(2).title, left().title, left().test.asks }, { "Stepper (1)", "Stepper (1)", false }, "keys after the focus went to the other panel and back")

    -- an open menu, here the panel's own, of its grip, has the keys, and the panel gets the one after it closed
    test.key("F1")
    test.move(rects[1].x + rects[1].width / 2, rects[1].y + 4)
    test.click(rects[1].x + rects[1].width / 2, rects[1].y + 4, 3)
    test.match(test.menu() ~= nil, true, "the panel's menu")
    test.key("Down")
    test.key("Escape")
    test.match({ test.menu() ~= nil, left().test.asks }, { false, true }, "the keys of a menu")
    test.match(press("Shift+Up"), { "Stepper (1)", "Shift+Up runs stepper.up" }, "the key after it")

    -- in C, the rival asks for the focused panel, which gets the press as a key that nothing takes
    test.match(press("F3", "Ctrl+9"), { "Stepper (1)", "Shift+Up runs stepper.up" }, "a key that the rival asked for")
    test.match(left().test.key, "Ctrl+9", "the panel's key")

    -- what a key runs where a key of a scope works: a panel type's own key wins over its plugin's, and that one runs in the plugin's other panel
    -- types; one for the whole tool runs wherever no narrower one does; the keys after the prefix are apart; one that clashes runs nothing
    local function uses(scope, key)
      return test.call("rival.uses", scope, key)
    end
    test.match({ uses("stepper.panel", "Shift+Up"), uses("stepper", "Shift+Up"), uses("", "Shift+Up"), uses("rival", "Shift+Up") }, {
      { ["stepper.up"] = "stepper.panel" }, { ["stepper.up"] = "stepper.panel", ["stepper.down"] = "stepper" },
      { ["stepper.up"] = "stepper.panel", ["stepper.down"] = "stepper" }, {},
    }, "a key of a panel type and of its plugin")
    test.match({ uses("", "Ctrl+9"), uses("stepper.panel", "Ctrl+9"), uses("prefix", "Ctrl+9") }, { { ["stepper.resetAll"] = "everywhere" }, { ["stepper.resetAll"] = "everywhere" }, {} },
      "a key for the whole tool")
    test.match({ uses("prefix", "Z"), uses("", "Z"), uses("", "Ctrl+R") }, { { ["stepper.resetAll"] = "prefix" }, {}, {} }, "a key after the prefix, and one that clashes")
  end,
}

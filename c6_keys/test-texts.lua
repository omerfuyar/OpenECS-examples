-- a text that names functions in braces shows the keys that run them now: the preset's hint, the stepper's panel, whose own keys come first, and
-- the texts that the rival says in C. The user's keys win over all, and when no key runs a function, its description shows
return {
  preset = "preset.lua",
  run = function(test)
    local function say(text)
      return test.call("rival.say", text)
    end

    -- the preset's keys win over the plugin's Up and Down, and a key after the prefix comes before one for the whole tool, as in the menus
    test.match(test.hint(), "Shift+Up and Shift+Down step the number, Ctrl+/ sets it back, and Alt+W, Z resets every panel", "the hint")
    test.match(test.panel(1).test.hint, "Ctrl+/ sets it back", "the panel's text")
    test.match(say("{rival.count} counts, after {ecs.prefix} come the core's keys"), "Ctrl+Q counts, after Alt+W come the core's keys", "a text in C")

    -- the rival has no panel, so it shows the key that the stepper's panels have, though none is in the whole tool
    test.match(say("{stepper.back} sets it back"), "Ctrl+/ sets it back", "another panel type's key")

    -- the user's settings win over every other key: the rival takes the stepper's, for the whole tool, and no key is left to set the number back
    test.call("rival.take", "Ctrl+/", true, false)
    test.match({ test.panel(1).test.hint, test.hint() }, {
      '"Set back to 0" sets it back',
      'Shift+Up and Shift+Down step the number, "Set back to 0" sets it back, and Alt+W, Z resets every panel',
    }, "a function that no key runs")
    test.match(say("{rival.count} counts"), "Ctrl+/ counts", "the user's key")
    test.key("Ctrl+/")
    test.match(test.call("rival.counted"), 1, "the user's key counts")

    -- in round brackets of its own, a function that no key runs goes with them; alone, it leaves nothing
    test.match({ say("Set back ({stepper.back})"), say("Set back ({stepper.back}) now"), say("Count ({rival.count})"), say("{stepper.back}") },
      { "Set back", "Set back now", "Count (Ctrl+/)", "" }, "a function in brackets")

    -- braces around anything that no key can run stay: a function that takes arguments, one that does not exist, and other texts
    test.match({ say("{rival.say} {rival.sing} {} {ecs.prefix {x = 1} }{"), say("no braces") }, { "{rival.say} {rival.sing} {} {ecs.prefix {x = 1} }{", "no braces" }, "other braces")

    -- the rival lets go of the key, and the stepper has it again
    test.call("rival.take", "Ctrl+/", false, false)
    test.match({ test.panel(1).test.hint, say("{rival.count} counts") }, { "Ctrl+/ sets it back", "Ctrl+Q counts" }, "the keys of before")

    -- a key for this tool alone wins over the user's for every tool, which holds again once the tool's goes
    test.call("rival.take", "Ctrl+/", true, true)
    test.match(say("{rival.count} counts"), "Ctrl+/ counts", "the user's key for this tool")
    test.call("rival.take", "Ctrl+/", false, true)
    test.match(say("{rival.count} counts"), "Ctrl+Q counts", "the keys without this tool's")

    -- the comma's key shows as a word, as commas separate keys, and a binding may name it so; code and files may write the comma too
    test.match({ test.call("rival.label", "Alt+W, ,"), test.call("rival.label", "Alt+W, Comma"), test.call("rival.label", "Ctrl+,") },
      { "Alt+W, Comma", "Alt+W, Comma", "Ctrl+Comma" }, "the comma's label")
    local counted = test.call("rival.counted")

    for _, key in ipairs({ "Ctrl+Comma", "Ctrl+," }) do
      test.call("rival.take", key, true, false)
      test.match(say("{rival.count} counts"), "Ctrl+Comma counts", key)
      test.key("Ctrl+,")
      test.key("Ctrl+Comma")
      test.call("rival.take", key, false, false)
    end

    test.match(test.call("rival.counted") - counted, 4, "each press of the comma's key, by either name")

    -- the core prefix is a setting
    test.setSetting("ecs.prefix", "Ctrl+Space")
    test.match(test.hint(), "Shift+Up and Shift+Down step the number, Ctrl+/ sets it back, and Ctrl+Space, Z resets every panel", "another prefix")
    test.setSetting("ecs.prefix", nil)

    -- and each shows as the user's keyboard labels it
    test.layout({ ["/"] = "-", ["-"] = "ß" })
    test.match({ test.hint(), say("({stepper.back})") }, { "Shift+Up and Shift+Down step the number, Ctrl+- sets it back, and Alt+W, Z resets every panel", "(Ctrl+-)" },
      "the keys on a German keyboard")
    test.match({ test.call("rival.label", "Alt+W, /"), test.call("rival.label", "{stepper.back}") }, { "Alt+W, -", "Ctrl+-" }, "the labels of keys, and of a function's")
  end,
}

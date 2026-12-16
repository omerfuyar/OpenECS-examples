return {
  preset = "preset.lua",
  run = function(test)
    test.match(test.panel(1), { type = "hello_c.greeting", title = "Greeting in C" })
    assert(test.panel(1).fault == nil, test.panel(1).fault)

    -- the type names hello_c.show as its open function, which the menu Panel runs: it opens a second greeting, where the menu alone would
    -- focus the open one
    test.call("ecs.app.menu")
    test.key("Right")
    test.text("Greeting")
    test.choose("Greeting in C")
    test.match(#test.panels(), 2, "the menu Panel ran the type's open function")
  end,
}

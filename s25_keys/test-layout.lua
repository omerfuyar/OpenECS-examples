-- the key list shows and changes keys as the user's keyboard labels them, also one that a binding names by a character that the keyboard does not
-- type by itself; and so do the keys after the prefix
return {
  preset = "preset.lua",
  run = function(test)
    local counter, list, listId
    for _, panel in ipairs(test.panels()) do
      if panel.type == "counter.panel" then
        counter = panel.id
      elseif panel.type == "keys.list" then
        list, listId = test.rect(panel.id), panel.id
      end
    end
    -- the middle of the shown row's key or button whose id starts with what it is
    local function at(kind)
      for id, rect in pairs(test.panel(listId).test.rects) do
        if id:sub(1, #kind) == kind then
          return list.x + rect.x + rect.width / 2, list.y + rect.y + rect.height / 2
        end
      end
      error("the key list shows no " .. kind)
    end
    local function press(key)
      local before = test.panel(counter).state.count
      test.key(key)
      return test.panel(counter).state.count - before
    end
    local function search(text)
      test.click(list.x + 400, list.y + 20)
      test.key("Ctrl+A")
      test.key("Backspace")
      test.text(text)
    end

    -- a German keyboard has ö where a US keyboard has ;, so the preset's Ctrl+; is Ctrl+ö there; both find its row. The label is a small letter only
    -- here, as the capital comes from the system's layout
    test.match(press("Ctrl+;"), 1, "the preset's key on a US keyboard")
    test.layout({ Y = "z", Z = "y", ["-"] = "ß", ["/"] = "-", [";"] = "ö" })
    test.match(press("Ctrl+ö"), 1, "the preset's key on a German keyboard")
    search("Ctrl+ö")
    test.match(#test.panel(listId).test.keys, 1, "one row for Ctrl+ö")
    search("ctrl+;")
    test.match(test.panel(listId).test.keys, { "Ctrl+ö" }, "the row's key as the keyboard labels it")

    -- the same key changes nothing, and another one takes its place; the preset's own is removed by the name that it has there, so on every keyboard
    test.click(at("key:"))
    test.key("Ctrl+ö")
    test.match(press("Ctrl+ö"), 1, "the key pressed again stays")
    test.click(at("key:"))
    test.key("Ctrl+L")
    test.match({ press("Ctrl+L"), press("Ctrl+ö") }, { 1, 0 }, "the new key counts, and the old one does nothing")
    test.layout()
    test.match({ press("Ctrl+L"), press("Ctrl+;") }, { 1, 0 }, "on a US keyboard too")

    -- a Lithuanian keyboard types letters where a US keyboard has digits, and digits only with AltGr: the keys of the workspaces are those keys, and
    -- show so
    test.layout({ ["1"] = "ą", ["2"] = "č", ["3"] = "ę" })
    test.key("Alt+W")
    local keys = test.panel(counter).test.keys
    test.match({ keys["ecs.workspace.switch2"], keys["ecs.layout.moveToWorkspace3"], keys["ecs.workspace.switch9"] }, { "č", "Shift+ę", "9" }, "the keys after the prefix")
    test.key("č")
    test.match(test.session().workspaces[2].number, 2, "Alt+W, then č goes to workspace 2")
    test.key("Alt+W")
    test.key("ą")
    test.key("Alt+W")
    test.key("ą")
    test.match(test.panel(counter).test.ended, { key = "ą", why = "Already on that workspace." }, "the key that ran nothing, as the keyboard labels it")
  end,
}

-- a row of the key list takes any key that is pressed for it, also one that runs something: the row then says what the key does, and one click, or
-- Return, gives it the key. Until then, nothing runs and nothing changes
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
    local function shown()
      return test.panel(listId).test
    end
    -- the middle of a key or a button, by its id
    local function at(id)
      local rect = shown().rects[id] or error("the key list shows no " .. id)
      return list.x + rect.x + rect.width / 2, list.y + rect.y + rect.height / 2
    end
    local function count()
      return test.panel(counter).state.count
    end
    -- how often a key press counts, while the row waits
    local function press(key)
      local before = count()
      test.key(key)
      return count() - before
    end
    -- how often it counts in the counter's panel: in the search, a key such as F2 is typing, and runs nothing
    local function runs(key)
      local rect = test.rect(counter)
      test.click(rect.x + 20, rect.y + rect.height - 20)
      return press(key)
    end
    -- the search shows the row of one key; a word of two, as "Ctrl+J" and "everywhere", tells it from another scope's
    local function search(text)
      test.click(list.x + 400, list.y + 20)
      test.key("Ctrl+A")
      test.key("Backspace")
      test.text(text)
    end

    -- the preset's F2 counts, as the row asks in place of running it; Escape, Cancel and a press elsewhere keep the row's key
    search("ctrl+j")
    test.click(at("key::Ctrl+J"))
    test.match({ press("F2"), shown().question }, { 0, 'F2 runs "Count one more".' }, "a key that runs something")
    test.key("Escape")
    test.match({ shown().question or false, shown().keys, runs("F2") }, { false, { "Ctrl+J" }, 1 }, "Escape")
    test.click(at("key::Ctrl+J"))
    test.key("F2")
    test.click(at("key::Ctrl+J:cancel"))
    test.match({ shown().question or false, shown().keys, runs("F2") }, { false, { "Ctrl+J" }, 1 }, "Cancel")
    test.click(at("key::Ctrl+J"))
    test.key("F2")
    test.click(list.x + 40, list.y + 57) -- the heading of Add a key, which no click acts on
    test.match({ shown().question or false, shown().keys, runs("F2") }, { false, { "Ctrl+J" }, 1 }, "a press elsewhere")

    -- Use it here gives the row the key, which its old one runs no more; Reset takes both back
    test.click(at("key::Ctrl+J"))
    test.key("F2")
    test.click(at("key::Ctrl+J:use"))
    search("f2")
    test.match({ shown().keys, runs("F2"), runs("Ctrl+J") }, { { "F2" }, 1, 0 }, "Use it here")
    test.click(at("reset::F2"))
    search("ctrl+j")
    test.click(at("reset::Ctrl+J"))
    test.match({ runs("F2"), runs("Ctrl+J") }, { 1, 1 }, "the preset's keys again")

    -- the question says where the key runs something else: a panel type's key, for a row of the whole tool, and the whole tool's for a panel type's row
    test.click(at("key::Ctrl+J"))
    test.key("Ctrl+B")
    test.match(shown().question, 'Ctrl+B runs "Count one more" in Counter.', "a panel type's key")
    test.key("Escape")
    search("ctrl+b")
    test.click(at("key:counter.panel:Ctrl+B"))
    test.key("Ctrl+J")
    test.match(shown().question, 'Ctrl+J runs "Count one more" everywhere.', "a key for the whole tool")
    test.key("Escape")

    -- the prefix comes before every other key, so no row but one after it can have it: the row says so, and waits for another key
    search("ctrl+j")
    test.click(at("key::Ctrl+J"))
    test.key("Alt+W")
    test.match({ shown().question, (pcall(test.popup, 1)), shown().rects["key::Ctrl+J:use"] == nil },
      { "Not used: Alt+W is the prefix, which comes before every other key.", false, true }, "the prefix")
    test.key("Ctrl+L")
    search("ctrl+l")
    test.match({ shown().question or false, shown().keys, runs("Ctrl+L") }, { false, { "Ctrl+L" }, 1 }, "the key after it")
    test.click(at("reset::Ctrl+L"))
    search("ctrl+j")
    test.click(at("reset::Ctrl+J"))

    -- a row of the keys after the prefix asks about those alone: K opens Keys there, where Ctrl+J runs nothing
    search("counter.count after the prefix")
    test.click(at("key:prefix:C"))
    test.key("K")
    test.match(shown().question, 'K runs "Open Keys".', "a key after the prefix")
    test.key("Ctrl+J")
    local before = count()
    test.key("Alt+W")
    test.key("Ctrl+J")
    test.match({ shown().keys, count() - before }, { { "Ctrl+J" }, 1 }, "the counter's new key after the prefix")
    test.click(at("reset:prefix:Ctrl+J"))
    search("removed after the prefix")
    test.click(at("reset:prefix:C"))

    -- Return on the chosen row waits for its key: held, it is not that key. Ctrl alone is no key either, and the mouse's back button is one
    search("ctrl+j")
    test.key("Down")
    test.keyEvent("Return", true, 1000)
    test.keyEvent("Return", true, 1500, true)
    test.keyEvent("Return", false, 1530)
    test.keyEvent("Left Ctrl", true, 1600)
    test.keyEvent("Left Ctrl", false, 1700)
    test.match({ shown().question or false, shown().keys }, { false, { "Ctrl+J" } }, "a held Return, and Ctrl alone")
    test.key("MouseBack")
    search("mouseback")
    test.match({ shown().keys, runs("MouseBack") }, { { "MouseBack" }, 1 }, "the mouse's back button")
    test.click(at("reset::MouseBack"))
    search("ctrl+j")
    test.click(at("reset::Ctrl+J"))

    -- a new key asks too, once its function is chosen
    test.click(at("new:key"))
    test.key("F2")
    test.match(shown().question or false, false, "no function yet")
    test.click(list.x + 200, list.y + 84)
    test.text("open")
    test.key("Return")
    test.click(at("new:key"))
    test.match(press("F2"), 0, "F2 for the new key")
    test.match(shown().question, 'F2 runs "Count one more".', "a new key that runs something")
    test.click(at("new:key:use"))
    test.match({ runs("F2"), runs("Ctrl+J") }, { 0, 1 }, "the key runs the new function in its place")
  end,
}

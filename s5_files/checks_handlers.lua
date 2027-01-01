-- the checks of what a tool does with the files panel's files, which the Lua plugin shelf and the C plugin shelf_c pass alike: files calls each
-- one's functions, and shows why one of them did not do what it was asked; plugin is the plugin's name

return function(test, plugin)
  local id = test.panels()[1].id
  local panel = test.rect(id)
  local function state()
    return test.panel(id).test
  end
  local function seen()
    return test.call(plugin .. ".seen")
  end
  -- the middle of the grid's tile of a number, in its first row
  local function tile(i)
    return panel.x + 216 + (i - 1) * 88, panel.y + 96
  end

  -- a folder of the test's own; a run that stopped early may have left it
  local folder = test.call("fs.folder", "executable") .. "examples/s5_files/" .. plugin .. "_texts/"
  local function exists(name)
    return test.call("fs.info", folder .. name) ~= nil
  end
  test.call("fs.remove", folder)
  for _, name in ipairs({ "apple.txt", "bread.txt", "cheese.txt" }) do
    assert(test.call("fs.write", folder .. name, "Some text.\n"))
  end
  test.call(plugin .. ".start", folder, "apple.txt")
  test.waitUntil(function()
    return state().count == 3
  end, 5, "the panel shows the shelf")
  test.wait()

  -- a press gives the chosen file, and Shift+Click the first of several and all of them
  test.click(tile(1))
  test.match(seen(), { chosen = "apple.txt", count = 1 }, plugin .. " gets the chosen file")
  local x, y = tile(3)
  test.click(x, y, 1, "Shift")
  test.match(seen(), { count = 3 }, plugin .. " gets every chosen file")

  -- a file that the panel chose by itself, for files.reveal, is the tool's once it is clicked, though it is chosen already
  test.call("files.reveal", "bread.txt")
  test.wait()
  test.match({ state().selected, seen().count }, { "bread.txt", 3 }, "files.reveal chooses without " .. plugin)
  test.click(tile(2))
  test.match(seen(), { chosen = "bread.txt", count = 1 }, plugin .. " gets the chosen file at its click")
  test.wait(0.6) -- the next press is no double click

  -- a double click opens a file whose kind no plugin opens
  test.click(tile(2))
  test.click(tile(2))
  test.match(seen(), { opened = "bread.txt" }, plugin .. " opens a file")

  -- the program that the user chose for the ending goes before the tool, and the panel shows why it does not start
  test.setSetting("process.programs", { txt = "openecs-no-such-program" })
  test.click(tile(3))
  test.click(tile(3))
  test.match({ seen().opened, state().message }, { "bread.txt", "cheese.txt did not open: no program 'openecs-no-such-program' is on the PATH" },
    "the user's program goes before " .. plugin)
  test.setSetting("process.programs", nil)

  -- Rename goes through the tool, whose cover follows its file, and the panel shows why the tool refuses a name
  local function rename(name)
    test.key("F2")
    test.key("Ctrl+A")
    test.text(name)
    test.key("Return")
    test.wait()
  end
  test.click(tile(1))
  rename("avocado.txt")
  test.match({ exists("apple.txt"), exists("avocado.txt"), seen().cover }, { false, true, "avocado.txt" }, plugin .. " renames its cover")
  local number = seen().followed

  -- the tool names no history, so history's own holds the rename, and Ctrl+Z and Ctrl+Y take it back and make it again, through the tool
  test.key("Ctrl+Z")
  test.match({ exists("apple.txt"), exists("avocado.txt"), seen().cover }, { true, false, "apple.txt" }, "Ctrl+Z takes the rename back")
  test.key("Ctrl+Y")
  test.match({ exists("avocado.txt"), seen().cover }, { true, "avocado.txt" }, "Ctrl+Y makes it again")
  test.match({ #seen().renames, seen().renames, seen().followed }, { 3, { number, number, number }, number },
    plugin .. " gets one number for the rename, its undo and its redo")
  rename("avocado.png")
  test.match({ #seen().renames, seen().renames[4] ~= number }, { 4, true }, "and another one for another rename")
  test.match({ exists("avocado.txt"), seen().cover, state().message }, { true, "avocado.txt", "The cover is a text, so its name ends with .txt." },
    "the panel shows why " .. plugin .. " refuses a name")
  test.key("Escape")

  -- the question before a delete ends with the tool's note, for the cover alone
  local function question(i)
    test.click(tile(i))
    test.key("Delete")
    local message = test.dialog().message
    test.key("Escape")
    return message
  end
  test.match(question(1):match("\n(It is the shelf's cover%.)$"), "It is the shelf's cover.", plugin .. "'s note on its cover")
  test.match(question(2):find("cover", 1, true), nil, "no note on another file")

  -- the tool is told what each change took away and brought: a shelf whose cover is deleted has none, and an undo brings both back
  test.click(tile(1))
  test.key("Delete")
  test.key("Return")
  test.waitUntil(function()
    return not exists("avocado.txt")
  end, 5, "the cover is deleted")
  test.match(seen().cover, "", plugin .. " has no cover")
  test.key("Ctrl+Z")
  test.match({ exists("avocado.txt"), seen().cover }, { true, "avocado.txt" }, "Ctrl+Z brings it back, as the cover")
  test.wait(0.6) -- the next press is no double click

  -- dropped text goes to the tool, and the panel shows why the tool does not take a second one
  x, y = tile(2)
  test.dropText(x, y, "Dropped words.")
  test.waitUntil(function()
    return exists("dropped.txt")
  end, 5, plugin .. " takes dropped text")
  test.match(test.call("fs.read", folder .. "dropped.txt"), "Dropped words.", "the dropped text")
  test.dropText(x, y, "More words.")
  test.match(state().message, "The shelf has room for one dropped text.", "the panel shows why " .. plugin .. " refuses a text")

  -- the tool's entry stands in the menu of a file, among those that show it, and gets its path; for a file that is no text it opens a menu of its
  -- own on the panel, and with several files chosen it is dimmed, as Open is
  local function menu(i)
    local mx, my = tile(i)
    test.click(mx, my, 3)
    test.wait()
    local labels, enabled = {}, {}
    for _, entry in ipairs(test.menu() or {}) do
      labels[#labels + 1] = entry.label
      enabled[entry.label or ""] = entry.enabled
    end
    return labels, enabled
  end
  assert(test.call("fs.write", folder .. "list.md", "- Dates\n"))
  test.waitUntil(function()
    return state().count == 5
  end, 5, "the panel shows a file that is no text")
  test.match(menu(2), { "New", "Open", "Show in file manager", "Make it the cover", "Rename", "Delete", "Show trash" }, plugin .. "'s entry in the menu")
  test.choose("Make it the cover")
  test.match(seen().cover, "bread.txt", plugin .. "'s entry gets the file")
  menu(5)
  test.choose("Make it the cover")
  test.wait()
  test.match({ seen().cover, test.menu()[1].label }, { "bread.txt", "Only a text can be the cover" }, plugin .. " opens a menu on the files panel")
  test.key("Escape")
  test.click(tile(1))
  x, y = tile(2)
  test.click(x, y, 1, "Ctrl")
  local _, enabled = menu(2)
  test.match({ enabled["Open"], enabled["Make it the cover"] }, { false, false }, "the entry is for one file")
  test.key("Escape")

  -- New's Card has the tool's templates, whose function makes the file, and the panel shows why it does not; Ctrl+Z takes the file away
  local function newCard(template, name)
    menu(1)
    test.choose("New")
    test.choose("Card")
    test.choose(template)
    test.wait()
    test.text(name)
    test.key("Return")
    test.wait()
  end
  newCard("Thanks", "card")
  test.match(state().message, "A card has a name of its own.", "the panel shows why " .. plugin .. " makes no card")
  test.key("Escape")
  newCard("Thanks", "guests")
  test.match(test.call("fs.read", folder .. "guests.card"), "Thanks: guests\n", plugin .. " makes a card from the template")
  test.key("Ctrl+Z")
  test.waitUntil(function()
    return not exists("guests.card")
  end, 5, "Ctrl+Z takes the card away")

  -- without the tool's functions, the panel renames by itself, tells the tool of no click and no double click, takes no text, and its menu has no
  -- entry of the tool's
  local function checkAlone(name, when)
    test.match(menu(1), { "New", "Open", "Show in file manager", "Rename", "Delete", "Show trash" }, "the menu once " .. when)
    test.choose("New")
    test.match(#test.menu(), 2, "New makes a folder or a file, and no card, once " .. when)
    test.key("Escape")
    test.key("Escape")
    test.click(tile(2))
    rename(name)
    test.match(exists(name), true, "the panel renames by itself once " .. when)
    test.dropText(x, y, "More words.")
    test.match(state().message, nil, "the panel takes no text once " .. when)
  end
  test.click(tile(1))
  test.call(plugin .. ".stop")
  checkAlone("bun.txt", plugin .. " took its functions back")
  test.wait(0.6)
  test.click(tile(2))
  test.click(tile(2))
  test.match(seen(), { opened = "bread.txt", chosen = "avocado.txt" }, plugin .. " gets nothing more")

  -- a tool that is disabled took nothing back, and files lets its functions go all the same
  test.call(plugin .. ".start", folder, "avocado.txt")
  test.wait()
  test.match(menu(2)[4], "Make it the cover", plugin .. "'s entry is back")
  test.key("Escape")
  test.call("shelf.disable", plugin)
  test.wait()
  checkAlone("biscuit.txt", plugin .. " is disabled")

  test.call("fs.remove", folder)
end

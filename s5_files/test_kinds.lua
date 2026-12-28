-- fs's kinds of file, from Lua and from C: the loaders' kinds, notes' from Lua with its open and make, kinds_c's from C, each extended by the
-- other; a kind with a folder beats one without, wherever the folder is in a path, a kind of names beats both, and a kind of folders holds
-- folders; two plugins that give one field, and two kinds of one ending or one name in one folder, are misuses; the files panel's pictures and New come from the kinds, and a kind goes when its plugin stops, here
-- as kinds_c's misuse disables it
return {
  preset = "preset.lua",
  run = function(test)
    local function kind(path)
      return test.call("fs.kindOf", path)
    end
    local function idOf(type)
      for _, panel in ipairs(test.panels()) do
        if panel.type == type then
          return panel.id
        end
      end
    end
    local files = idOf("files.tree")
    local function state()
      return test.panel(files).test
    end
    local folder = test.panel(idOf("notes.opened")).state.folder

    -- image registers the files that it reads; an ending matches in any case, and kinds_c gives image's kind an opener from C
    test.match(kind("art/photo.PNG"), { name = "image", label = "Image", view = "image", icon = "fileImage", opens = true, makes = false }, "image's kind")
    -- notes' kind from Lua, with the colour that kinds_c gives it from C
    test.match(kind("apples.txt"), { name = "notes", label = "Note", icon = "fileText", color = "#98c379", opens = true, makes = true, folder = "" }, "notes' kind")
    -- the kind whose folder holds the file and is the longest wins
    test.match(kind("fruit/kiwi.txt"), { name = "notes" }, "a note in fruit")
    test.match(kind("fruit/dried/dates.txt"), { name = "notes.dried", folder = "fruit/dried/", color = "accent", opens = true, makes = true }, "a dried note")
    -- a kind of folders holds the folders directly inside its folder, whose paths end with a slash
    test.match(kind("fruit/dried/"), { name = "notes.basket", folders = true, icon = "folderPackage" }, "a basket")
    test.match({ kind("fruit/dried/deep/"), kind("fruit/"), kind("fruit/dried") }, {}, "no kind for a folder deeper, the folder itself, or a file")
    -- a kind's folder matches wherever it is in a path, at its start or after a slash
    test.match(kind("garden/fruit/dried/figs.txt"), { name = "notes.dried" }, "a dried note deeper")
    test.match(kind("garden/fruit/pears/"), { name = "notes.basket" }, "a basket deeper")
    test.match(kind("garden/nofruit/dried/figs.txt"), { name = "notes" }, "a folder matches after a slash only")
    -- a kind of names holds a file of its name in any folder, before the kinds of its ending, whatever their folders
    test.match(kind("shopping.txt"), { name = "notes.shopping", names = { "shopping.txt" }, extensions = {} }, "a shopping note")
    test.match(kind("fruit/dried/Shopping.TXT"), { name = "notes.shopping" }, "a shopping note among the dried, in any case")
    -- kinds_c's kind of names from C, without extensions, under kitchen/ wherever it is
    test.match({ kind("kitchen/recipe"), kind("home/kitchen/pies/RECIPE") }, { { name = "kinds_c.recipe", folder = "kitchen/" }, { name = "kinds_c.recipe" } }, "recipes")
    test.match({ kind("RECIPE"), kind("kitchen/recipe.txt") }, { nil, { name = "notes" } }, "no recipe outside a kitchen, or of another name")
    -- kinds_c's kind from C, with the view that notes gives it from Lua; kinds_c may load before notes, as the extension waits for its kind
    test.match(kind("shopping.list"), { name = "kinds_c", label = "List", view = "text", extensions = { "list" }, opens = true, makes = true }, "kinds_c's kind")
    test.match(kind("readme"), nil, "a file without an ending")

    -- listKinds gives them all by name
    local names = {}
    for _, each in ipairs(test.call("fs.listKinds")) do
      names[each.name] = true
    end
    test.match({ names.image, names.kinds_c, names.notes, names["notes.dried"], names["notes.basket"], names["notes.shopping"], names["kinds_c.recipe"] }, { true, true, true, true, true, true, true }, "listKinds")

    -- openFile calls the opener of the file's kind, a C function here; makeFile its maker, which gives why it fails
    test.match({ test.call("fs.openFile", "art/photo.png") }, { true }, "openFile opens an image")
    test.match(test.call("kinds_c.opened"), "art/photo.png", "with kinds_c's opener")
    local made, why = test.call("fs.makeFile", "kinds_c", "groceries")
    test.match({ made, why }, { nil, "lists are written by hand, not made as groceries" }, "makeFile gives the maker's why")
    local opened, notOpened = test.call("fs.openFile", "readme")
    test.match({ opened, notOpened ~= nil }, { nil, true }, "a file of no kind does not open")

    -- a field that another plugin gives already, a second kind of an ending in a folder, and a field that an extension never gives are
    -- misuses: the call fails with what the check says
    local function problem(...)
      local called, said = pcall(test.call, ...)
      return not called and tostring(said) or "no misuse"
    end
    test.match({
      problem("fs.registerKind", { name = "notes.again", label = "Again", extensions = { "txt" } }):find("both hold the files ending in .txt", 1, true) ~= nil,
      problem("fs.extendKind", "kinds_c", "notes", { icon = "file" }):find("has its icon from notes already, so kinds_c cannot give it", 1, true) ~= nil,
      problem("fs.extendKind", "kinds_c", "image", { extensions = { "webp" } }):find("has no field 'extensions'", 1, true) ~= nil,
      problem("fs.registerKind", { name = "notes.loud", label = "Loud", extensions = { "TXT" } }):find("in lower case", 1, true) ~= nil,
      problem("fs.registerKind", { name = "notes.list", label = "List", names = { "Shopping.txt" } }):find("both hold what is named Shopping.txt", 1, true) ~= nil,
      problem("fs.registerKind", { name = "notes.deep", label = "Deep", names = { "a/shopping.txt" } }):find("without a folder", 1, true) ~= nil,
      problem("fs.registerKind", { name = "notes.none", label = "None" }):find("or its files' names", 1, true) ~= nil,
    }, { true, true, true, true, true, true, true }, "the misuses")
    test.match(#test.misuses(), 7, "the misuses, each once")

    -- the files panel's tiles take their pictures from the kinds: a list's is kinds_c's icon, and an image's a small picture of it
    test.call("fs.write", folder .. "shopping.list", "Milk.\n")
    test.call("fs.copy", folder .. "../../../s22_viewer/gallery/halves.png", folder .. "halves.png")
    test.waitUntil(function()
      return state().icons["shopping.list"] and state().icons["halves.png"] == "image"
    end, 5, "the tiles of a list and an image, whose picture is read in the background")
    test.match(state().icons, { ["shopping.list"] = "fileData", ["halves.png"] = "image", ["apples.txt"] = "fileText" }, "the tiles' pictures")

    -- New offers each kind that a plugin makes, by name: kinds_c's lists, then notes; a maker that fails says why in the panel
    local panel = test.rect(files)
    test.click(panel.x + 300, panel.y + panel.height - 20, 3)
    test.choose("New")
    local labels = {}
    for _, entry in ipairs(test.menu()) do
      labels[#labels + 1] = entry.label
    end
    test.match(labels, { "Folder", "List", "Note", "Dried note", "File" }, "New's kinds")
    test.choose("List")
    test.wait()
    test.text("groceries")
    test.key("Return")
    test.wait()
    test.match(state().message, "lists are written by hand, not made as groceries", "the panel says why the list was not made")
    test.match(state().naming ~= nil, true, "and the field stays, with what was typed")
    test.key("Escape")
    test.wait()
    test.match(state().naming, nil, "until Escape")

    -- C code cannot be stopped in the middle, so a misuse from C, here a second opener for notes' kind, disables the plugin whose callback
    -- made it (OpenECS DESIGN 1.4); its kind, and what it gives other kinds, go when it stops
    test.call("kinds_c.clash")
    test.wait()
    local misuses = test.misuses()
    assert(#misuses == 1 and misuses[1]:find("has its open from notes already, so kinds_c cannot give it", 1, true), misuses[1])
    test.match({ kind("shopping.list"), kind("apples.txt").color, kind("art/photo.png").opens, kind("kitchen/RECIPE") }, { nil, nil, false, nil }, "kinds_c's kinds and gifts are gone")
    test.wait()
    test.match(state().icons, { ["shopping.list"] = "file" }, "a list is a page with its ending on it")

    test.call("fs.remove", folder .. "shopping.list")
    test.call("fs.remove", folder .. "halves.png")
  end,
}

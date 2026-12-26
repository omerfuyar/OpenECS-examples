-- fs's files and folders: it reads and writes files, moves, copies and removes files and folders with all in them, and moves them to the
-- system's trash; each gives true, or nil and why in Lua (OpenECS DESIGN 10.8); the test calls fs as a plugin does, through test.call
return {
  preset = "preset_watch.lua",
  run = function(test)
    local function call(name, ...)
      return test.call("fs." .. name, ...)
    end
    local function exists(path)
      return call("info", path) ~= nil
    end
    -- a relative path of fs starts at the executable's folder, so the test's folder is whole
    local root = call("folder", "executable") .. "examples/s5_files/fs_files/"
    call("remove", root)

    -- write makes the folders above the file, and replaces a file whole; read gives its bytes, a zero byte too
    test.match({ call("write", root .. "a/b/one.txt", "first") }, { true }, "write makes the folders above the file")
    test.match({ call("write", root .. "a/b/one.txt", "one\0two") }, { true }, "write replaces the file")
    test.match(call("read", root .. "a/b/one.txt"), "one\0two", "read gives the bytes")
    test.match(call("list", root .. "a/b/", ".one.txt.*new"), {}, "write leaves no hidden file behind")
    -- each write's hidden file has a name of its own, so a file that a stopped write left there stops no other
    test.match({ call("write", root .. "a/b/.one.txt.new", "left") }, { true }, "a hidden file as an old write left it")
    test.match({ call("write", root .. "a/b/one.txt", "one\0two") }, { true }, "write passes by a hidden file left there")
    test.match(call("read", root .. "a/b/.one.txt.new"), "left", "and leaves it as it was")
    test.match(#call("list", root .. "a/b/", ".one.txt.*new"), 1, "and leaves no hidden file of its own")
    call("remove", root .. "a/b/.one.txt.new")
    -- a file that a program reads: Linux gives its name to the new one at once; Windows refuses while the file is open, so write waits a little,
    -- then says why and leaves the file whole
    local held = assert(io.open(root .. "a/b/one.txt", "rb"))
    local wrote, inUse = call("write", root .. "a/b/one.txt", "three")
    held:close()
    if package.config:sub(1, 1) == "\\" then
      test.match({ wrote == nil, (inUse or ""):find("one.txt is open in another program", 1, true) ~= nil }, { true, true }, "write says that a file is in use")
      test.match(call("read", root .. "a/b/one.txt"), "one\0two", "and leaves it as it was")
      test.match(call("list", root .. "a/b/", ".one.txt.*new"), {}, "with no hidden file beside it")
    else
      test.match({ wrote, inUse }, { true }, "write replaces a file that a program reads")
    end
    test.match({ call("write", root .. "a/b/one.txt", "one\0two") }, { true }, "write replaces the file once it is closed")
    -- a file that is marked read-only goes as any other, with the folder that holds it, as git's objects do
    test.match({ call("write", root .. "marked/deep/kept.txt", "kept") }, { true }, "a file to mark")
    os.execute(package.config:sub(1, 1) == "\\" and ('attrib +R "%s"'):format((root .. "marked/deep/kept.txt"):gsub("/", "\\"))
      or ('chmod a-w "%s"'):format(root .. "marked/deep/kept.txt"))
    test.match({ call("remove", root .. "marked") }, { true }, "remove takes a read-only file away")
    test.match(exists(root .. "marked"), false, "and its folder")
    -- readPart gives a part, fewer bytes at the end, and an empty text past it
    test.match(call("readPart", root .. "a/b/one.txt", 4, 2), "tw", "readPart gives a part")
    test.match(call("readPart", root .. "a/b/one.txt", 4, 100), "two", "fewer bytes at the end")
    test.match(call("readPart", root .. "a/b/one.txt", 100, 10), "", "an empty text past the end")
    local data, why = call("read", root .. "a")
    test.match({ data == nil, why ~= nil }, { true, true }, "a folder is not read, and fs says why")

    -- copy takes a folder with all in it, and refuses a path that is taken and a folder into itself
    test.match({ call("copy", root .. "a", root .. "c") }, { true }, "copy copies a folder")
    test.match(call("read", root .. "c/b/one.txt"), "one\0two", "with the files in it")
    local copied, taken = call("copy", root .. "a/b/one.txt", root .. "c/b/one.txt")
    test.match({ copied == nil, (taken or ""):find("there already", 1, true) ~= nil }, { true, true }, "copy refuses a path that is taken")
    test.match(call("copy", root .. "a", root .. "a/b/inner") == nil, true, "a folder is not copied into itself")
    test.match(exists(root .. "a/b/inner"), false, "and nothing is left of it")

    -- move moves a file or a folder, making the folders above, and refuses a path that is taken
    test.match({ call("move", root .. "c", root .. "d/e") }, { true }, "move moves a folder")
    test.match({ exists(root .. "c"), call("read", root .. "d/e/b/one.txt") }, { false, "one\0two" }, "with all in it")
    test.match(call("move", root .. "a/b/one.txt", root .. "d/e/b/one.txt") == nil, true, "move refuses a path that is taken")
    test.match(exists(root .. "a/b/one.txt"), true, "and leaves the file where it was")

    -- remove removes a folder with all in it, for good; a path that is not there is removed already
    test.match({ call("remove", root .. "d") }, { true }, "remove removes a folder with all in it")
    test.match(exists(root .. "d"), false, "it is gone")
    test.match({ call("remove", root .. "d") }, { true }, "a path that is not there is removed already")

    -- trash moves a folder to the system's trash, which the test has its own of (OpenECS DESIGN 17.5): on Linux, the Trash specification's
    -- files/ and info/ in $XDG_DATA_HOME/Trash; Windows has no XDG folders, and there it is the Recycle Bin, which the test does not look in
    local trashData = os.getenv("XDG_DATA_HOME")
    test.match({ call("trash", root .. "a") }, { true }, "trash moves a folder to the trash")
    test.match(exists(root .. "a"), false, "it is gone from its folder")
    if trashData then
      local trash = trashData .. "/Trash/"
      test.match(call("read", trash .. "files/a/b/one.txt"), "one\0two", "and in the trash, with all in it")
      call("remove", trash)
    end
    local trashed, gone = call("trash", root .. "a")
    test.match({ trashed == nil, gone ~= nil }, { true, true }, "a path that is not there is not trashed")

    -- setExecutable gives a file the mark that lets it run, where the system has one, and takes it away
    call("write", root .. "run.sh", "#!/bin/sh\nexit 7\n")
    test.match({ call("setExecutable", root .. "run.sh", true) }, { true }, "setExecutable marks a file")
    if package.config:sub(1, 1) == "/" then
      local ran = { os.execute("'" .. root .. "run.sh'") }
      test.match(ran[#ran], 7, "the marked file runs")
      test.match({ call("setExecutable", root .. "run.sh", false) }, { true }, "setExecutable takes the mark away")
      ran = { os.execute("'" .. root .. "run.sh' 2>/dev/null") }
      test.match(ran[#ran] ~= 7, true, "the file without the mark does not run")
    end
    local marked, missing = call("setExecutable", root .. "nothing.sh", true)
    test.match({ marked == nil, missing ~= nil }, { true, true }, "a file that is not there is not marked, and fs says why")

    -- currentFolder is the folder the program started in, whole and ending with /, which a relative path does not start at
    local current = call("currentFolder")
    test.match({ type(current), current:sub(-1), current:find("\\", 1, true) }, { "string", "/" }, "currentFolder is whole, with / between its folders and at its end")
    test.match(call("isInside", current .. "a.txt", current), true, "a file in the working folder is inside it")

    -- isInside compares full forms: a folder is inside itself, .. is passed through, and a name that only starts the same is not inside
    test.match(call("isInside", root, root), true, "a folder is inside itself")
    test.match(call("isInside", root .. "a/b/../c.txt", root .. "a"), true, "a path through .. that stays is inside")
    test.match(call("isInside", root .. "a/../../outside.txt", root), false, "a path through .. that leaves is not inside")
    test.match(call("isInside", root .. "ab/c.txt", root .. "a"), false, "a name that starts as the folder's is not inside it")
    -- the executable's folder may have Windows's \, as SDL gives it, so the drive is read after / takes its place
    test.match(call("isInside", root .. "a.txt", (root:gsub("\\", "/")):match("^%a:/") or "/"), true, "every full path is inside the root")
    local windows = package.config:sub(1, 1) == "\\"
    test.match(call("isInside", root:upper() .. "A.TXT", root), windows, "on Windows, a path in another case is inside; elsewhere it is not")

    call("remove", root)
    test.match(test.errors(), {}, "the errors")
  end,
}

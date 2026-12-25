-- The setting process.programs names the program that opens the files of an ending, so process.openPath starts that one, and not the system's; what is no
-- ending or no program is refused, with why, and a command's words are split as a terminal splits them

return {
  preset = "preset.lua",
  run = function(test)
    -- the test's folder for io, and for openPath, whose relative path starts at the program's folder
    local folder, ours = debug.getinfo(1, "S").source:match("^@(.*[/\\])"), "examples/s13_process/"
    local files = { "photo.PNG", "pack.tar.gz", "name with spaces.txt" }

    -- the program here makes a file beside the opened one, whose name says which command ran
    local maker = package.config:sub(1, 1) == "\\" and "cmd /c copy nul" or "touch"
    test.setSetting("process.programs", { png = maker .. " {file}.png-made", [".gz"] = maker .. " {file}.gz-made", ["tar.gz"] = maker .. " {file}.tar-made",
      txt = maker .. ' "{file}.txt-made"' })

    -- an ending counts in any case and with or without its point, and the longest one wins
    local programs = {}

    for i, name in ipairs({ "a/photo.PNG", "pack.tar.gz", "pack.gz", "png", "notes.md", "a.png/readme" }) do
      programs[i] = test.call("process.programOf", name):match("{file}%.(%a+)%-made") or ""
    end

    test.match(programs, { "png", "tar", "gz", "", "", "" }, "the programs of the files' endings")

    for i, ending in ipairs({ "png", "tar", "txt" }) do
      local path = folder .. files[i]
      local made = path .. "." .. ending .. "-made"
      io.open(path, "wb"):close()
      test.match(test.call("process.openPath", ours .. files[i]), true, "openPath of " .. files[i])
      test.waitUntil(function()
        local file = io.open(made, "rb")
        return file ~= nil and file:close()
      end, 10, "the program of " .. ending .. " ran on " .. files[i])
      os.remove(made)
      os.remove(path)
    end

    -- a folder opens with the system, which a test does not start, and a program that is not there says so
    test.match(test.call("process.openPath", ours), true, "a folder")
    test.setSetting("process.programs", { lua = "openecs-no-such-program --new" })
    test.match({ test.call("process.openPath", ours .. "test_programs.lua") }, { nil, "no program 'openecs-no-such-program' is on the PATH" }, "a missing program")

    -- what is no ending or no program is refused; the settings window says why (OpenECS DESIGN 12.2)
    for i, wrong in ipairs({ { "gimp" }, { ["*.png"] = "gimp" }, { ["."] = "gimp" }, { png = " " }, { png = 3 } }) do
      test.match(pcall(test.setSetting, "process.programs", wrong), false, "wrong programs, " .. i)
    end

    test.match(test.setting("process.programs"), { lua = "openecs-no-such-program --new" }, "the setting after what it refused")
    test.match(test.call("process.words", '  "C:/Program Files/Editor/editor.exe"  --new\t"" {file}'), { "C:/Program Files/Editor/editor.exe", "--new", "", "{file}" }, "a command's words")
    test.match(test.call("process.words", ""), {}, "no words")
  end,
}

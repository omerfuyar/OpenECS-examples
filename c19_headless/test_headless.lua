-- OpenECS runs without windows on the tool in Lua and in C: the words of each file go to standard output and nothing else does, a file that is not
-- there is an error of the log, and the run ends once every file is counted. What would show something says why it does not. And such a run leaves the
-- log file and the last session of the user's own tool as they are

-- what the plugins asks and asks_c write
local ASKED = {
  "lua: panel 'asks.panel' is not opened (a headless run opens none)",
  "lua: the dialog is not shown (a headless run opens none)",
  "lua: the dialog is not shown (a headless run opens none)",
  "lua: the session is not saved to 'asks.session.lua' (a headless run has no layout)",
  "lua: the preset 'launcher' is not opened (a headless run opens none)",
  "lua: 0",
  "c: a panel: SHUResult_ErrPrivileges",
  "c: a file dialog: SHUResult_ErrPrivileges",
  "c: a message: SHUResult_ErrPrivileges",
  "c: a session: SHUResult_ErrPrivileges",
  "c: a preset: SHUResult_ErrPrivileges",
}

return {
  preset = "preset_test.lua",
  run = function(test)
    local folder = test.call("fs.folder", "executable")
    local program = folder .. (jit.os == "Windows" and "OpenECS.exe" or "OpenECS")

    -- runs OpenECS in the example's folder, and gives the lines of its output, its errors, which hold the log, and its exit code
    local function run(arguments, environment)
      local started = assert(test.call("process.start", { program, "--headless", table.unpack(arguments) }, folder .. "examples/c19_headless/", environment or {}))
      local output, errors, code = "", "", nil

      test.waitUntil(function()
        local exited, status = test.call("process.exited", started)
        output ..= test.call("process.read", started)
        errors ..= test.call("process.readErrors", started)
        code = status
        return exited
      end, 60, "OpenECS without windows")

      local lines = {}

      for line in output:gmatch("[^\r\n]+") do
        lines[#lines + 1] = line
      end

      return lines, errors, code
    end

    for _, preset in ipairs({ "preset.lua", "preset_c.lua" }) do
      local lines, errors, code = run({ "--fresh", "--preset", preset, "letter.txt", "gone.txt" })
      test.match(code, 0, preset .. ": the exit code of a run that wrote:\n" .. errors)
      test.match(#lines, 1, preset .. ": the lines of the output")
      test.match(lines[1]:match("^5 .*c19_headless/letter%.txt$") ~= nil, true, preset .. ": the letter's words: " .. lines[1])
      test.match(errors:match("error[^\n]*c19_headless/gone%.txt: ") ~= nil, true, preset .. ": the file that is not there, in:\n" .. errors)
    end

    local asked, warnings, code = run({ "--fresh", "--preset", "preset_asks.lua" })
    test.match({ asked, code }, { ASKED, 0 }, "what a run without windows has none of, in a run that wrote:\n" .. warnings)

    -- OpenECS's folder is in XDG_DATA_HOME on Linux (OpenECS DESIGN 16), so the run has a user of its own there, whose tool keeps its session
    if jit.os == "Windows" then
      return
    end

    local home = os.tmpname()
    os.remove(home)
    local tool = home .. "/OpenECS/tools/openecs.example.words/"
    assert(test.call("fs.makeFolder", tool))
    local kept = { [home .. "/OpenECS/OpenECS.log"] = "the log of the tool", [tool .. "session.lua"] = "the session of the tool" }

    for path, text in pairs(kept) do
      assert(test.call("fs.write", path, text))
    end

    assert(test.call("fs.write", home .. "/OpenECS/settings.lua", 'return { ["ecs.keepSession"] = true }'))
    local lines, errors = run({ "--preset", "preset.lua", "letter.txt" }, { "XDG_DATA_HOME=" .. home })
    test.match({ #lines, errors:find("warning", 1, true) }, { 1 }, "the run beside the user's tool, which wrote:\n" .. errors)

    for path, text in pairs(kept) do
      test.match(test.call("fs.read", path), text, path)
      os.remove(path)
    end

    -- nothing else is in the folders, so they are empty now
    os.remove(home .. "/OpenECS/settings.lua")

    for _, path in ipairs({ tool, home .. "/OpenECS/tools/", home .. "/OpenECS/", home }) do
      test.match({ test.call("fs.remove", path) }, { true }, "the folder " .. path)
    end
  end,
}

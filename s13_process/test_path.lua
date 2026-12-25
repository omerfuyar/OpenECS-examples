-- A program is found as a terminal finds it: a name in the folders of the PATH, here in an OpenECS that gets a PATH with one more folder and
-- runs path.lua, and a relative path from the folder that the program runs in, which itself starts at OpenECS's folder
return {
  preset = "preset_nested.lua",
  run = function(test)
    local folder = test.call("fs.folder", "executable")
    local windows = jit.os == "Windows"
    local programs = folder .. "examples/s13_process/my programs"

    -- a variable of the list replaces the tool's, on Windows in any case of its name
    local path = (windows and "Path=" or "PATH=") .. programs .. (windows and ";" or ":") .. os.getenv("PATH")
    local program = folder .. (windows and "OpenECS.exe" or "OpenECS")
    local output, code = test.call("process.run", { program, "--test", folder .. "examples/s13_process/path.lua" }, "", { path }, "")
    test.match(code, 0, "path.lua passes, which wrote:\n" .. tostring(output))

    local said, status = test.call("process.run", { "./greet", "a", "path" }, "examples/s13_process/my programs", {}, "")
    test.match({ said:match("^%S*"), status }, { "[a][path]", 0 }, "a relative path, from a relative folder")

    local missing, _, why = test.call("process.run", { "./no-such-program" }, programs, {}, "")
    test.match({ missing == nil, why }, { true, "'./no-such-program' is not there" }, "a path to nothing")
  end,
}

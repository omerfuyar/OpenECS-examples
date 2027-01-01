-- A computer without git: missing.lua runs in an OpenECS whose PATH has no folder with a git
return {
  preset = "preset.lua",
  run = function(test)
    local windows = jit.os == "Windows"
    local folders = {}
    for folder in os.getenv("PATH"):gmatch(windows and "[^;]+" or "[^:]+") do
      local has = false
      for _, name in ipairs(windows and { "git.exe", "git.cmd", "git.bat" } or { "git" }) do
        has = has or test.call("fs.info", folder .. "/" .. name) ~= nil
      end
      folders[#folders + 1] = not has and folder or nil
    end
    local path = (windows and "Path=" or "PATH=") .. table.concat(folders, windows and ";" or ":")
    local folder = test.call("fs.folder", "executable")
    local program = folder .. (windows and "OpenECS.exe" or "OpenECS")
    local output, code = test.call("process.run", { program, "--test", folder .. "examples/s27_git/missing.lua" }, "", { path }, "")
    test.match(code, 0, "missing.lua passes, which wrote:\n" .. tostring(output))
    local _, warnings = output:gsub("no program 'git' is on the PATH", "")
    test.match(warnings, 2, "a warning for the folder and one for Look again, in:\n" .. output)
  end,
}

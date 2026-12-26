-- a native plugin that reloads loads from a hidden copy of its library, so its build can replace the library; each load makes a new copy, and
-- unloading removes the old one

local folder = debug.getinfo(1, "S").source:match("^@(.*[/\\])") .. "hello_c/"
local windows = package.config:sub(1, 1) == "\\"

-- the name of a library, or of its copy, as the core gives it on this system
local function library(prefix)
  if windows then
    return folder .. prefix .. "hello_c.dll"
  end

  local apple = io.open(folder .. "libhello_c.dylib", "rb")

  if apple then
    apple:close()
    return folder .. prefix .. "libhello_c.dylib"
  end

  return folder .. prefix .. "libhello_c.so"
end

local function exists(path)
  local file = io.open(path, "rb")

  if file then
    file:close()
  end

  return file ~= nil
end

return {
  preset = "preset_reload.lua",
  run = function(test)
    test.match(test.panel(1), { type = "hello_c.greeting", fault = nil })
    assert(exists(library(".reload-0-")), "hello_c loads from a copy of its library")

    -- writing the library again, as a build does, reloads the plugin from a new copy. A new file takes the library's place, as a linker's does: another test
    -- may run from the library now, and writing into it would crash that test. On Windows, which protects a loaded library, it is written in place
    local file = assert(io.open(library(""), "rb"))
    local bytes = file:read("a")
    file:close()
    local written = windows and library("") or library(".new-")
    file = assert(io.open(written, "wb"))
    file:write(bytes)
    file:close()
    assert(windows or os.rename(written, library("")))

    -- the core checks the files every second, and reloads a plugin once they stay the same for one check
    test.waitUntil(function() return exists(library(".reload-1-")) end, 10, "the reload loads from a new copy")
    -- the old library is unloaded after the new one loaded, at a later pass of the loop, and its copy goes then
    test.waitUntil(function() return not exists(library(".reload-0-")) end, 10, "the reload removes the old copy")
    test.match(test.panel(1), { type = "hello_c.greeting", title = "Greeting in C", fault = nil }, "the panel after the reload")
  end,
}

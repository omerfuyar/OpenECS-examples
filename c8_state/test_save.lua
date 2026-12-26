-- a plugin saves the session to a file of its own, over the one that is there. On Linux a program that reads the old file is in nobody's way;
-- Windows refuses while the file is open, so the save waits a little, then says why and leaves the old file whole (OpenECS DESIGN 13.4)
return {
  preset = "preset.lua",
  run = function(test)
    local path = test.call("marks.saveSession", "marks.lua")
    local function dots()
      local file = assert(io.open(path, "rb"))
      local text = file:read("*a")
      file:close()
      return select(2, text:gsub("%f[%w]15%f[%W]", ""))
    end
    test.match(dots(), 0, "the first save holds no dot at 15, 15")

    local panel = test.rect(1)
    test.click(panel.x + 15, panel.y + 15)
    local held = assert(io.open(path, "rb"))
    local saved, why = test.call("marks.saveSession", "marks.lua")
    held:close()

    if package.config:sub(1, 1) == "\\" then
      test.match({ saved == nil, dots() }, { true, 0 }, "a file that is open stays as it was")
      test.match((why or ""):find("marks.lua", 1, true) ~= nil, true, "and the save says which: " .. tostring(why))
    else
      test.match({ saved, dots() }, { path, 2 }, "the save replaces a file that a program reads")
    end

    test.match({ test.call("marks.saveSession", "marks.lua"), dots() }, { path, 2 }, "the save replaces the file once it is closed")
  end,
}

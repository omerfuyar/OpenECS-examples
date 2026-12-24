-- the C canvas's plugin is disabled while it exports in the background: an image that a worker writes is finished, one that waits is dropped,
-- and the plugin's code goes only then (OpenECS DESIGN 9.10). So each file is whole or not there, and none comes later. Enabled again, the
-- plugin starts anew, and its canvas draws and exports as before

local folder = debug.getinfo(1, "S").source:match("^@(.*[/\\])")

-- whether an exported image is whole, as its header says how many bytes follow; nil if the file is not there
local function isWhole(path)
  local file = io.open(path, "rb")
  if not file then
    return nil
  end
  local image = file:read("*a")
  file:close()
  local header, width, height = image:match("^(P6\n(%d+) (%d+)\n255\n)")
  return header ~= nil and #image == #header + width * height * 3
end

return {
  preset = "preset-switch.lua",
  run = function(test)
    local function export(path)
      os.remove(path)
      test.key("Ctrl+E")
      test.fileDialog({ path })
    end

    -- more images than the workers write at once; the canvas has no stroke yet, so the core asks about no unsaved work before it disables
    local paths = {}
    for i = 1, 24 do
      paths[i] = ("%sbusy-%d.ppm"):format(folder, i)
    end
    export(paths[1])
    test.waitUntil(function() return isWhole(paths[1]) ~= nil end, 10, "the first image is being written")
    for i = 2, #paths do
      export(paths[i])
    end
    test.call("switch.disable")
    test.wait()
    test.match(test.panel(1).fault, "the panel's type is missing", "the canvas of a disabled plugin")

    test.match(isWhole(paths[1]), true, "an image that was being written is finished")
    for _, path in ipairs(paths) do
      assert(isWhole(path) ~= false, path .. " is whole, or not there")
      os.remove(path)
    end
    test.wait(0.3)
    for _, path in ipairs(paths) do
      test.match(isWhole(path), nil, path .. ", after the plugin was disabled")
    end

    test.call("switch.enable")
    test.wait()
    local rect = test.rect(1)
    test.drag(rect.x + 40, rect.y + 60, rect.x + 240, rect.y + 60)
    test.match(test.panel(1).unsaved, true, "the canvas draws again")
    export(paths[1])
    test.waitUntil(function() return isWhole(paths[1]) end, 10, "the canvas exports again")
    os.remove(paths[1])
    test.match(test.errors(), {}, "the errors")
  end,
}

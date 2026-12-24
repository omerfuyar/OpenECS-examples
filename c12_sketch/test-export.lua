-- Ctrl+E exports a canvas as a PPM image, to a file that the system's save dialog chooses; a test answers that dialog itself

local folder = debug.getinfo(1, "S").source:match("^@(.*[/\\])")
local isWhole = dofile(folder .. "ppm.lua")

return {
  preset = "preset.lua",
  run = function(test)
    test.call("ecs.workspace.switch2")
    local canvas = test.rect(test.session().workspaces[2].windows[1][1].panels[1].id)
    test.drag(canvas.x + 50, canvas.y + 60, canvas.x + 200, canvas.y + 150)

    -- the Lua canvas asks with ecs.dialog.show, which does not wait; while a test runs, the dialog waits for test.fileDialog
    test.key("Ctrl+E")
    test.match(test.fileDialog(), { type = "saveFile", location = "canvas.ppm", many = false, filters = { { name = "PPM images", pattern = "ppm" } } }, "the export dialog")

    -- an empty list cancels the dialog, as the user does, and nothing is written
    test.fileDialog({})
    test.match(test.fileDialog(), nil, "no dialog after the answer")

    -- a list of paths answers it: the canvas's function gets them, and writes the image there
    local path = folder .. "exported.ppm"
    os.remove(path)
    test.key("Ctrl+E")
    test.fileDialog({ path })
    test.match(isWhole(path), true, "the image is written")

    -- Ctrl+O imports strokes with an open dialog that starts at the last export's file: the systems' open dialogs start in a folder, so
    -- the core gives the file's folder (OpenECS DESIGN 7.7), from Lua and from C alike
    test.key("Ctrl+O")
    test.match(test.fileDialog(), { type = "openFile", location = folder, many = false, filters = { { name = "Strokes", pattern = "txt" } } },
      "an open dialog given a file starts in its folder, from Lua")
    test.fileDialog({})
    test.call("ecs.workspace.switch1")
    local cCanvas = test.rect(test.session().workspaces[1].windows[1][1].panels[1].id)
    test.drag(cCanvas.x + 50, cCanvas.y + 60, cCanvas.x + 200, cCanvas.y + 150)
    os.remove(path)
    test.key("Ctrl+E")
    test.fileDialog({ path })
    test.waitUntil(function() return isWhole(path) end, 10, "the C canvas's image, which a worker writes")
    test.key("Ctrl+O")
    test.match(test.fileDialog(), { type = "openFile", location = folder }, "and from C")
    test.fileDialog({})
    os.remove(path)
  end,
}

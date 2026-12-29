-- A tool of notes, built on the files panel: the files plugin shows a folder and does what a files panel does, and the
-- tool tells it which folder and what a click does, and registers its notes as a kind of file with fs, which says how a note
-- opens and how New makes one. Here a click shows a note's first line, and a double click opens the note, both in a panel of
-- the tool's own. fs reads and writes the notes, as it does
-- every file and folder, the same from Lua and C: fs.read reads a whole file, fs.readPart a part of one, and fs.write writes one whole.
-- The panel follows the folder with fs's watch, so a note that another program adds shows in it too. Show in Files chooses the
-- opened note in the files panel, as a tool shows there the file of what the user works on, unless the panel is locked.
-- Each change that the files panel makes, a New, a rename, a move or a delete, is a record of history's, so Ctrl+Z in the panel takes it back. The
-- panel tells the tool what each took away and brought, so an opened note closes when it is deleted, and opens again when Ctrl+Z brings it back.

local ecs = require("ecs")
local files = require("files")
local ui = require("ui")
local fs = require("fs")
local history = require("history")

local folder = ecs.plugin.folder .. "folder/"
local opened = "" -- the last file that the files panel opened, by its path in the folder
local chosen = "" -- the file that a click chose

-- the plugin's own event, which its panels redraw on
ecs.event.declare("shown", "A click chose a note, or a double click opened one: its path in the folder")

-- the folder that the files panel shows; a path ends with a slash
files.setFolder(folder)
-- the history that the panel's changes go into, and that Ctrl+Z acts on in the panel; without it, they go into the tool's default history
-- (OpenECS-std DESIGN 29). A delete sends the file to the system's trash, and the panel keeps a copy while the tool runs, which an undo brings back
files.setHistory(history.open("notes"))

-- fs keeps the kinds of file that plugins register (OpenECS-std DESIGN 10): loaders, such as image, say which files they read, and a
-- tool says which it opens and makes. A kind's name is its plugin's, or that, a dot and more, and it goes when the plugin stops. The files
-- panel shows each file by its kind, and a viewer as its view says: image, sound or text.
local function open(path)
  opened = path
  ecs.event.emit("notes.shown", path)
end

-- open and make are kept callbacks (OpenECS DESIGN 10.4): fs calls open at a double click on a note in the files panel, and make at its
-- New, with the path in the shown folder that the panel's name field gives; fs's functions give true, or false and why, which the panel shows
fs.registerKind({ name = "notes", label = "Note", extensions = { "txt" }, icon = "fileText", view = "text" }, open, function(path)
  return fs.write(files.folder() .. path .. ".txt", "A new note.\n")
end)
-- a kind with a folder holds the files under it alone, and beats a kind without one, as the longest folder wins: the dried notes are in the
-- accent. New makes its files there: chosen in another folder, it asks for the name in the nearest fruit/dried/, so make gets a path in it
fs.registerKind({ name = "notes.dried", label = "Dried note", extensions = { "txt" }, folder = "fruit/dried/", icon = "fileText", color = "accent" }, open, function(path)
  return fs.write(files.folder() .. path .. ".txt", "A dried note.\n")
end)
-- a kind of files by their names: a file named shopping.txt, in any folder, is a shopping note, before notes' kind of its ending, and before
-- the dried notes' kind, whose folder is nearer; New does not offer it, as it has no make
fs.registerKind({ name = "notes.shopping", label = "Shopping note", names = { "shopping.txt" }, icon = "fileData" })
-- a kind of folders holds the folders directly inside its folder; kindOf tells a folder by the slash at its path's end
fs.registerKind({ name = "notes.basket", label = "Basket", folders = true, folder = "fruit/", icon = "folderPackage" })
-- a plugin gives another plugin's kind a field that it lacks, here kinds_c's lists, which its C plugin registers; the kind may come later
fs.extendKind(ecs.plugin.name, "kinds_c", { view = "text" })

local told = nil ---@type { gone: string[], came: string[], change: integer }? the last change of the panel's
local closed = {} ---@type table<integer, string> the opened note that each change took away, by the change's number

-- The panel made a change, or an undo or a redo of one, with the paths that it took away and brought: the opened note closes with its file, and
-- opens again when the same change brings the file back.
local function follow(gone, came, change)
  told = { gone = gone, came = came, change = change }
  for _, path in ipairs(gone) do
    if path == opened then
      closed[change] = opened
      open("")
    end
  end
  for _, path in ipairs(came) do
    if path == closed[change] then
      open(path)
    end
  end
end

-- the tool's part of what the panel does with its files: files calls each function with a file's path in the folder, and does the rest itself. Here
-- a click, or Up and Down, chooses a file, and the tool follows the panel's changes; shelf gives the others too
files.setHandlers(function(path)
  chosen = path
  ecs.event.emit("notes.shown", path)
end, nil, nil, nil, follow)
-- text dropped from another application on a folder becomes a note in it; a panel's own drag type is taken the same way
files.acceptDrops("text", function(text, dir)
  return fs.write(folder .. dir .. "dropped note.txt", tostring(text))
end)

-- each panel's state is an object of Notes, whose functions are methods
local Notes = {}
Notes.__index = Notes

function Notes.create(panel)
  return setmetatable({ panel = panel }, Notes)
end

function Notes:view()
  local text = "Click a note to see its first line, and double-click it to open it."
  if chosen ~= "" and opened ~= chosen then
    -- the first line is in the note's start, so a long note is not read whole; a read that fails gives nil and why
    local start = fs.readPart(folder .. chosen, 0, 200) or ""
    text = chosen .. ": " .. start:match("^[^\n]*")
  elseif opened ~= "" then
    text = opened .. "\n\n" .. (fs.read(folder .. opened) or "")
  end
  -- Show in Files shows the opened note in the files panel, unless the panel is locked
  return ui.column({ padding = 8, gap = 8 }, {
    ui.button("Show in files", { id = "show", tooltip = "Choose the opened note in the files panel", onClick = function()
      files.reveal(opened)
    end }),
    ui.text(text, { wrap = true }),
  })
end

-- what the tests read
function Notes:saveState()
  return { opened = opened, chosen = chosen, folder = folder, data = ecs.path.data(), told = told }
end

ecs.panel.registerType(ui.panelType({
  name = "opened",
  title = "Opened",
  redrawOn = { "notes.shown" },
  create = Notes.create,
  view = Notes.view,
  saveState = Notes.saveState,
}))

-- A tool's side of the files panel: a shelf of texts, one of which is its cover. It tells files what it does with the files that the panel shows,
-- with files.setHandlers and files.acceptDrops (OpenECS-std DESIGN 29), whose functions files keeps and calls later. shelf_c does the same in C.

local ecs = require("ecs")
local files = require("files")
local fs = require("fs")

local folder = ""
local cover = "" -- the cover's path in the folder, which a rename changes too
local seen = {} -- what the panel gave last
local full = false -- whether a dropped text took the shelf's place for one

-- a click, a key or a rectangle chose files: the first, and all of them
local function choose(path, paths)
  seen.chosen, seen.count = path, #paths
end

-- a double click on a text opens it here, as no plugin opens its kind
local function open(path)
  seen.opened = path
end

-- the tool renames in place of the panel, so what names the file follows; the panel shows why it does not
local function rename(from, to)
  if from == cover and not to:match("%.txt$") then
    return false, "The cover is a text, so its name ends with .txt."
  end
  local moved, why = fs.move(folder .. from, folder .. to)
  if moved and from == cover then
    cover = to
  end
  return moved, why
end

-- a text that the question before a delete adds; an empty one adds nothing
local function deleteNote(path)
  return path == cover and "It is the shelf's cover." or ""
end

-- text dropped from another application becomes a file in the folder that it lands in; the panel shows why it does not
local function drop(text, at)
  if full then
    return false, "The shelf has room for one dropped text."
  end
  local written, why = fs.write(folder .. at .. "dropped.txt", tostring(text))
  full = written == true
  return written, why
end

ecs.service.register({
  start = {
    sig = "void(string folder, string cover)",
    doc = "Show the shelf's folder in the files panel\n@param folder The folder's path, ending with a slash\n@param cover The cover's path in the folder",
    fn = function(shelf, first)
      folder, cover, seen, full = shelf, first, {}, false
      files.setFolder(folder)
      files.setHandlers(choose, open, rename, deleteNote)
      files.acceptDrops("text", drop)
    end,
  },
  stop = {
    sig = "void()",
    doc = "Leave the files to the panel, which does what it does without a tool",
    fn = function()
      files.setHandlers()
      files.acceptDrops("text", nil)
    end,
  },
  seen = {
    sig = "value()",
    doc = "Give what the files panel gave last: the opened file, the chosen one and how many were chosen; and the cover",
    fn = function()
      return { opened = seen.opened, chosen = seen.chosen, count = seen.count, cover = cover }
    end,
  },
})

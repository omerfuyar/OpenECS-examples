-- A tool's side of the files panel: a shelf of texts, one of which is its cover. It tells files what it does with the files that the panel shows,
-- with files.setHandlers, files.acceptDrops, files.setMenuEntry and files.setTemplates (OpenECS-std DESIGN 29), whose functions files keeps and calls
-- later. shelf_c does the same in C.

local ecs = require("ecs")
local files = require("files")
local fs = require("fs")

local folder = ""
local cover = "" -- the cover's path in the folder, which a rename changes too
local lost = {} -- the cover that each change of the panel's took away, by the change's number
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

-- the tool renames in place of the panel, so what names the file follows; the panel shows why it does not. follow gets the change's number next, and
-- an undo and a redo have it too
local function rename(from, to, change)
  seen.renames = seen.renames or {}
  seen.renames[#seen.renames + 1] = change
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

-- the panel made a change, or an undo or a redo of one: a shelf whose cover is deleted has none, until an undo of that change brings it back
local function follow(gone, came, change)
  seen.followed = change
  for _, path in ipairs(gone) do
    if path == cover then
      cover, lost[change] = "", cover
    end
  end
  for _, path in ipairs(came) do
    if path == lost[change] then
      cover = path
    end
  end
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

-- the tool's entry in the menu of a file or a folder: a text becomes the cover, and for anything else a menu of the tool's says why it does not
local function makeCover(path, panel)
  if path:match("%.txt$") then
    cover = path
  else
    panel:openMenu({ { label = "Only a text can be the cover", enabled = false } })
  end
end

-- the shelf's cards, which New makes from a template
fs.registerKind({ name = "shelf.card", label = "Card", extensions = { "card" }, icon = "fileText" })

local function makeCard(path, template)
  if path == "card" then
    return false, "A card has a name of its own."
  end
  return fs.write(folder .. path .. ".card", template .. ": " .. path .. "\n")
end

ecs.service.register({
  start = {
    sig = "void(string folder, string cover)",
    doc = "Show the shelf's folder in the files panel\n@param folder The folder's path, ending with a slash\n@param cover The cover's path in the folder",
    fn = function(shelf, first)
      folder, cover, lost, seen, full = shelf, first, {}, {}, false
      files.setFolder(folder)
      files.setHandlers(choose, open, rename, deleteNote, follow)
      files.acceptDrops("text", drop)
      files.setMenuEntry("Make it the cover", "Put this text on the shelf's front", makeCover)
      files.setTemplates("shelf.card", { "Birthday", "Thanks" }, makeCard)
    end,
  },
  -- a plugin may be disabled at any time, by the user or by another plugin, without a word to files; shelf_c depends on this one, so it goes first
  disable = {
    sig = "void(string plugin)",
    doc = "Disable a shelf\n@param plugin shelf or shelf_c",
    fn = function(plugin)
      ecs.plugins.disable("shelf_c")
      if plugin == "shelf" then
        ecs.plugins.disable("shelf")
      end
    end,
  },
  stop = {
    sig = "void()",
    doc = "Leave the files to the panel, which does what it does without a tool",
    fn = function()
      files.setHandlers()
      files.acceptDrops("text", nil)
      files.setMenuEntry("Make it the cover", "", nil)
      files.setTemplates("shelf.card", nil, nil)
    end,
  },
  seen = {
    sig = "value()",
    doc = "Give what the files panel gave last: the opened file, the chosen one and how many were chosen; the cover; and the numbers of the last change and of each rename",
    fn = function()
      return { opened = seen.opened, chosen = seen.chosen, count = seen.count, cover = cover, followed = seen.followed, renames = seen.renames }
    end,
  },
})

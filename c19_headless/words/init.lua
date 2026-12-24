-- Counts the words of text files, in a panel, or without windows for a script. Started with --headless, OpenECS opens no window and makes no panel,
-- while the plugins' functions, timers, events, workers and background work run as with windows (OpenECS DESIGN 13.6). So a script, or a computer
-- without a display, uses the tool's own code. Such a run goes on until a plugin quits it, or the system ends it, as Ctrl+C in a terminal does.

local ecs = require("ecs")
local ui = require("ui")

-- ui's own styles, which its standard views use too
local STYLES = ui.styles()

-- the files in the order they came, each with its path, and its words, or why it has none, once its worker ended
local files = {}

-- the files whose worker still counts
local counting = 0

-- the open panels, which each count draws again; without windows there are none
local panels = {}

-- writes a count for the script that started the run: standard output is the tool's own, as the log goes to standard error
local function write(file)
  if file.words then
    io.write(("%d %s\n"):format(file.words, file.path))
  else
    ecs.log.error(("%s: %s"):format(file.path, file.why))
  end
end

local function count(path)
  local file = { path = path }
  files[#files + 1] = file
  counting += 1

  assert(ecs.worker.start({
    file = "count.lua",
    input = path,

    done = function(ok, result)
      file.words, file.why = ok and result.words, ok and result.why or not ok and result
      counting -= 1

      if ecs.app.isHeadless() then
        write(file)
      end

      -- the run without windows did all it was asked for; it ends once this function has returned
      if ecs.app.isHeadless() and counting == 0 then
        ecs.app.quit()
      end

      for panel in pairs(panels) do
        panel:redraw()
      end
    end,
  }))
end

-- each panel's state is an object of Words, whose functions are methods
local Words = {}
Words.__index = Words

function Words.create(panel)
  panel:acceptDrops({ "file-list" })
  panels[panel] = true
  return setmetatable({ panel = panel }, Words)
end

function Words:view()
  local rows = {}

  for i, file in ipairs(files) do
    rows[i] = ui.property(file.path:match("[^/\\]*$"), {}, { ui.text(file.words and ("%d words"):format(file.words) or file.why or "Counting") })
  end

  rows[1] = rows[1] or ui.text("Drop text files here to count their words.", { wrap = true })
  return ui.column({ style = STYLES.view }, rows)
end

function Words:event(event)
  if event.type == "drop" then
    for _, path in ipairs(event.value) do
      count(path)
    end
  end
end

function Words:destroy()
  panels[self.panel] = nil
end

-- what the panel shows, for the test
function Words:testState()
  return files
end

-- a type is registered without windows too, and nothing makes a panel of it then
ecs.panel.registerType(ui.panelType({
  name = "panel",
  title = "Words",

  create = Words.create,

  view = Words.view,

  event = Words.event,

  destroy = Words.destroy,

  testState = Words.testState,
}))

ecs.service.register({
  -- the preset names it in open, so the core calls it for each file of the command line, with its full path, once the tool has started
  open = { sig = "void(string path)", doc = "Counts the words of a file", fn = count },
})

-- A to-do list whose functions a script, or another program, uses too: the field outside offers a function outside the tool (OpenECS DESIGN 10.12).
-- What such a function takes and gives is data with names, which any program can write. Its arguments come from anybody, so it says why it fails with
-- ecs.fail, where a function that only plugins call checks them with ecs.check.

local ecs = require("ecs")
local ui = require("ui")

-- ui's own styles, which its standard views use too
local STYLES = ui.styles()

-- a day, which a call from outside gives as a table of its fields; it is registered before the functions whose signatures name it
ecs.struct.register("date", "int year, int month, int day")

---@class tasks.Task
---@field number integer
---@field text string
---@field urgent boolean
---@field due? { year: integer, month: integer, day: integer }

---@type tasks.Task[]
local tasks = {}
local count = 0

-- the open panels, which each change draws again
local panels = {}

local function changed()
  for panel in pairs(panels) do
    panel:redraw()
  end
end

local function add(text, urgent)
  if not text:find("%S") then
    return nil, ecs.fail("a task needs a text")
  end

  count += 1
  tasks[#tasks + 1] = { number = count, text = text, urgent = urgent }
  changed()
  return count
end

-- a function without a result gives only why it failed, or nothing
local function setDue(number, due)
  if due.month < 1 or due.month > 12 or due.day < 1 or due.day > 31 then
    return ecs.fail(("no month %d has a day %d"):format(due.month, due.day))
  end

  for _, task in ipairs(tasks) do
    if task.number == number then
      task.due = due
      changed()
      return
    end
  end

  return ecs.fail(("no task has the number %d"):format(number))
end

-- a worker writes the file, as a plugin never waits for the disk; the call from outside ends once done runs, with the number of tasks, or why the file
-- does not hold them
local function save(path, done)
  local lines = {}

  for i, task in ipairs(tasks) do
    lines[i] = task.text .. "\n"
  end

  assert(ecs.worker.start({
    file = "save.lua",
    input = { path = path, text = table.concat(lines) },
    done = function(ok, why)
      if ok and why == nil then
        done(#lines)
      else
        done(nil, ecs.fail(why))
      end
    end,
  }))
end

-- each panel's state is an object of Tasks, whose functions are methods
local Tasks = {}
Tasks.__index = Tasks

function Tasks.create(panel)
  panels[panel] = true
  return setmetatable({ panel = panel, text = "" }, Tasks)
end

function Tasks:view()
  local rows = {}

  for i, task in ipairs(tasks) do
    local due = task.due and ("%d-%02d-%02d"):format(task.due.year, task.due.month, task.due.day)
    rows[i] = ui.property(("%d  %s"):format(task.number, task.text), {}, { ui.text(due or task.urgent and "Now" or "") })
  end

  return ui.column({ style = STYLES.view }, {
    ui.field(self.text, { id = "text", placeholder = "A new task", onChange = function(text) self.text = text end, onSubmit = function(text)
      self.text = add(text, false) and "" or text
    end }),
    ui.column({ gap = 4 }, rows),
  })
end

function Tasks:destroy()
  panels[self.panel] = nil
end

ecs.panel.registerType(ui.panelType({
  name = "panel",
  title = "Tasks",

  create = Tasks.create,

  view = Tasks.view,

  destroy = Tasks.destroy,
}))

ecs.service.register({
  add = {
    sig = "int(string text, bool urgent, out string error)",
    doc = "Adds a task\n@param text What is to be done\n@param urgent Whether it cannot wait\n@return The task's number",
    outside = true,
    fn = add,
  },
  setDue = {
    sig = "void(int number, struct<tasks.date> due, out string error)",
    doc = "Says by which day a task is to be done\n@param number The task's number",
    outside = true,
    fn = setDue,
  },
  list = {
    sig = "value<tasks.Task[]>()",
    doc = "Gives the tasks",
    outside = true,
    fn = function() return tasks end,
  },

  -- its work ends after it returned, so a last done gives what it gives. string<path> says that a text is a path: whatever is outside writes one from the
  -- folder that it is in, as a script does, and the function gets a full path
  save = {
    sig = "void(string<path> path, keep fn<void(int count, string error)> done)",
    doc = "Writes the tasks into a file, each on a line\n@param path The file's path\n@param done Gets the number of tasks",
    outside = true,
    fn = save,
  },

  -- not offered: a key or another plugin runs it, and nothing outside does
  clear = {
    sig = "void()",
    doc = "Removes every task",
    fn = function()
      tasks = {}
      changed()
    end,
  },
})

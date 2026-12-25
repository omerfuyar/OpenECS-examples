-- what a call from outside does with the to-do list's functions, for the lists in Lua and in C: tasks and remote name the plugins that take part
return function(test, tasks, remote)
  -- calls an offered function and gives its result, or nil and why it failed; the call may end later
  local function call(name, arguments)
    local ended, result, why = false, nil, nil

    test.call(remote .. ".call", tasks .. "." .. name, arguments, function(...)
      test.match(ended, false, name .. " ends once")
      ended, result, why = true, ...
    end)

    test.waitUntil(function() return ended end, 10, "the end of " .. name)
    return result, why
  end

  -- what is offered, by name, with what each function takes and gives; clear is not among them
  local offered = {}

  for _, entry in ipairs(test.call(remote .. ".list")) do
    offered[#offered + 1] = entry.name:match("^" .. tasks .. "%.") and entry or nil
  end

  test.match(offered, {
    { name = tasks .. ".add", description = "Adds a task",
      parameters = {
        { name = "text", type = "string", description = "What is to be done" },
        { name = "urgent", type = "bool", description = "Whether it cannot wait", optional = true },
      },
      results = { { name = "result", type = "int", description = "The task's number" } } },
    { name = tasks .. ".list", description = "Gives the tasks", parameters = {}, results = { { name = "result", type = "value", luaType = "tasks.Task[]" } } },
    { name = tasks .. ".save", description = "Writes the tasks into a file, each on a line",
      parameters = { { name = "path", type = "string", path = true, description = "The file's path" } }, results = { { name = "count", type = "int" } } },
    { name = tasks .. ".setDue", description = "Says by which day a task is to be done",
      parameters = {
        { name = "number", type = "int", description = "The task's number" },
        { name = "due", type = "struct", struct = tasks .. ".date",
          fields = { { name = "year", type = "int" }, { name = "month", type = "int" }, { name = "day", type = "int" } } },
      },
      results = {} },
  }, "what is offered")
  test.match({ offered[1].parameters[1].optional == nil, offered[2].parameters[1] == nil }, { true, true }, "a text that a call needs")

  -- the arguments come by their names, or as a list in their order, and a bool may be left out
  test.match({ call("add", { text = "Buy milk", urgent = true }) }, { 1 }, "arguments by their names")
  test.match({ call("add", { "Water the plants" }) }, { 2 }, "arguments in their order")
  test.match({ call("setDue", { number = 1, due = { year = 2026, month = 12, day = 24 } }) }, {}, "a function that gives nothing")
  test.match(call("list"), {
    { number = 1, text = "Buy milk", urgent = true, due = { year = 2026, month = 12, day = 24 } },
    { number = 2, text = "Water the plants", urgent = false },
  }, "a value, with the struct in it")

  -- the call says why it failed, for the function's own reasons
  test.match({ select(2, call("add", { "  " })), select(2, call("setDue", { 7, { year = 2026, month = 1, day = 1 } })) },
    { "a task needs a text", "no task has the number 7" }, "why a function failed")

  -- and the function does not run when the arguments are not its own
  local date = { year = 2026, month = 1, day = 1 }
  local wrong = {
    { "add", nil, ("'%s.add' needs the argument 'text', of the type string"):format(tasks) },
    { "add", { 12 }, ("the argument 'text' of '%s.add' is not of the type string"):format(tasks) },
    { "add", { "Buy", true, 3 }, ("'%s.add' takes string text, bool urgent, not 3 arguments"):format(tasks) },
    { "add", { text = "Buy", hurry = true }, ("'%s.add' takes string text, bool urgent, not 'hurry'"):format(tasks) },
    { "add", { "Buy", urgent = true }, ("the arguments of '%s.add' are a list in their order, or a table by their names"):format(tasks) },
    { "add", "Buy", ("the arguments of '%s.add' are a list in their order, or a table by their names"):format(tasks) },
    { "list", { 1 }, ("'%s.list' takes nothing, not 1 arguments"):format(tasks) },
    { "setDue", { 1.5, date }, ("the argument 'number' of '%s.setDue' is not of the type int"):format(tasks) },
    { "setDue", { 1, "tomorrow" }, ("the argument 'due' of '%s.setDue' is not of the type %s.date"):format(tasks, tasks) },
    { "setDue", { 1, { year = 2026, month = 1 } }, ("the argument 'due' of '%s.setDue' is not of the type %s.date: its field 'day' is missing or of another type"):format(tasks, tasks) },
    { "clear", nil, ("no function '%s.clear' is offered outside the tool"):format(tasks) },
    { "paint", nil, ("no function '%s.paint' is offered outside the tool"):format(tasks) },
  }

  for _, case in ipairs(wrong) do
    local result, why = call(case[1], case[2])
    test.match({ result == nil, why }, { true, case[3] }, "a wrong call")
  end

  test.match(#call("list"), 2, "the tasks after the wrong calls")

  -- save's call ends once the file is written, or cannot be
  local folder = debug.getinfo(1, "S").source:match("^@(.*[/\\])")
  local path = folder .. "saved.txt"
  test.match({ call("save", { path = path }) }, { 2 }, "the number of saved tasks")
  local file = assert(io.open(path, "rb"))
  test.match(file:read("*a"), "Buy milk\nWater the plants\n", "the saved tasks")
  file:close()
  os.remove(path)
  local count, why = call("save", { path = folder .. "gone/saved.txt" })
  test.match({ count == nil, type(why) }, { true, "string" }, "a file in a folder that is not there")

  -- a plugin that calls the function as any other gets the same: what the work gave, or nil and why it failed (OpenECS DESIGN 10.8); only a path from
  -- outside is made full, so the failure names it as this call gives it
  local got = {}

  for i, name in ipairs({ "saved.txt", "gone/saved.txt" }) do
    test.call(tasks .. ".save", folder .. name, function(...)
      got[i] = { select("#", ...), ... }
    end)
  end

  test.waitUntil(function() return got[1] and got[2] end, 10, "the calls of save as a service")
  os.remove(path)
  test.match({ got[1][1], got[1][2], got[1][3] == nil }, { 2, 2, true }, "the end of work")
  test.match({ got[2][1], got[2][2] == nil, got[2][3] }, { 2, true, why and why:sub(why:find(folder, 1, true) or 1) }, "the end of work that failed")

  test.match(test.panel(1).fault, nil, "the list's panel")
  test.match(test.errors(), {}, "the errors")
end

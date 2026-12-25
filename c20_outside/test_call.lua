-- calls from the command line, as a script makes them (OpenECS DESIGN 13.6): what is written after --call, what a call prints, and the status that it ends
-- with: 0, or 1 when its function failed, or 2 when the call itself is wrong

-- what follows why a call is wrong
local HELP = "\n--services lists the functions that the tool offers, and what each takes.\n"

-- what --services prints for a to-do list, whose plugin is named in place of tasks
local SERVICES = [[
tasks.add text [urgent]
  Adds a task
  text    string  What is to be done
  urgent  bool    Whether it cannot wait
  -> int  The task's number

tasks.list
  Gives the tasks
  -> list of tasks

tasks.save path
  Writes the tasks into a file, each on a line
  path  path  The file's path
  -> int  count

tasks.setDue number due
  Says by which day a task is to be done
  number  int  The task's number
  due     { year = int, month = int, day = int }
]]

-- on Windows, a line that a program prints ends with \r\n
local function lines(text)
  return (text:gsub("\r\n", "\n"))
end

return {
  preset = "preset_call.lua",
  run = function(test)
    local folder = test.call("fs.folder", "executable")
    local program = folder .. (jit.os == "Windows" and "OpenECS.exe" or "OpenECS")
    local place = folder .. "examples/c20_outside/"

    -- runs OpenECS in the example's folder with a preset, and gives its output, its errors, which hold the log, and its status
    local function run(preset, arguments, input)
      local started = assert(test.call("process.start", { program, "--fresh", "--preset", preset, unpack(arguments) }, place, {}))
      local output, errors, code = "", "", nil

      if input then
        assert(test.call("process.write", started, input))
        test.call("process.closeInput", started)
      end

      test.waitUntil(function()
        local exited, status = test.call("process.exited", started)
        output ..= test.call("process.read", started)
        errors ..= test.call("process.readErrors", started)
        code = status
        return exited
      end, 60, "a call from the command line")

      return output, errors, code
    end

    -- calls a function, and checks what the call prints, what it says of a failure, and its status
    local function call(preset, arguments, output, errors, status, input)
      local printed, written, code = run(preset, { "--call", unpack(arguments) }, input)
      test.match({ lines(printed), lines(written), code }, { output, errors or "", status or 0 }, "what a call of " .. table.concat(arguments, " ") .. " prints")
    end

    -- the to-do lists in Lua and in C
    for preset, tasks in pairs({ ["preset.lua"] = "tasks", ["preset_c.lua"] = "tasks_c" }) do
      call(preset, { tasks .. ".add", "Buy milk", "true" }, "1\n")
      call(preset, { tasks .. ".add", "--urgent" }, "1\n")
      call(preset, { tasks .. ".list" }, "{}\n")

      -- a relative path starts at the folder where the call was written
      call(preset, { tasks .. ".save", "ignore.saved.txt" }, "0\n")
      test.match({ test.call("fs.remove", place .. "ignore.saved.txt") }, { true }, "the file that the call wrote")

      -- why a function failed goes to the errors, and is said once
      call(preset, { tasks .. ".add", " " }, "", "OpenECS: a task needs a text\n", 1)
      call(preset, { tasks .. ".setDue", "7", "{ year = 2026, month = 12, day = 24 }" }, "", "OpenECS: no task has the number 7\n", 1)

      -- so does what is wrong with the call itself, whose function does not run
      local wrong = {
        { { ".add" }, "'%s.add' needs the argument 'text', of the type string" },
        { { ".add", "Buy", "yes" }, "the argument 'urgent' of '%s.add' is not of the type bool" },
        { { ".add", "Buy", "true", "--fresh" }, "'%s.add' takes string text, bool urgent, not 3 arguments" },
        { { ".setDue", "one", "{ year = 2026, month = 12, day = 24 }" }, "the argument 'number' of '%s.setDue' is not of the type int" },
        { { ".setDue", "1", '{ "year": 2026 }' }, "the argument 'due' of '%s.setDue' is not a table as Lua writes it, such as { done = true }: '}' expected near ':'" },
        { { ".clear" }, "no function '%s.clear' is offered outside the tool" },
      }

      for _, case in ipairs(wrong) do
        call(preset, { tasks .. case[1][1], unpack(case[1], 2) }, "", "OpenECS: " .. case[2]:format(tasks) .. HELP, 2)
      end

      local output, errors, code = run(preset, { "--services" })
      local expected = SERVICES:gsub("tasks%.", tasks .. "."):gsub("list of tasks", "tasks.Task[]")
      test.match({ lines(output), errors, code }, { expected, "", 0 }, "the functions that " .. tasks .. " offers")
    end

    -- every type, as the command line writes it; several results are printed as a table of them, which Lua reads
    local bytes = "a\0b\r\n\xff"
    assert(test.call("fs.write", place .. "ignore.bytes", bytes))

    for _, echo in ipairs({ "echo", "echo_c" }) do
      local values = { "true", "-7", "9007199254740992", "0.5", "1e-1", "#102030FF", "çay ☕", "ignore.bytes", '{ 1, "two\\nlines", three = { true } }',
        "{ x = 1.5, y = -2, marks = { 3, 4 } }" }
      local output, errors, code = run("preset_test.lua", { "--call", echo .. ".back", unpack(values) })
      test.match({ errors, code, select(2, output:gsub("\n", "")) }, { "", 0, 1 }, echo .. ": a call with every type, printed on one line")
      test.match(assert(loadstring("return " .. output))(), {
        on = true, count = -7, big = 9007199254740992, ratio = 0.5, exact = 0.1, tint = "#102030FF", text = "çay ☕", bytes = bytes,
        any = { 1, "two\nlines", three = { true } }, point = { x = 1.5, y = -2, marks = { 3, 4 } },
      }, echo .. ": every type")
      call("preset_test.lua", { echo .. ".measure", "tea", "'s" }, "{ result = \"tea's\", length = 5, half = { marks = { 1, 2 }, x = 2.5, y = 0.5 } }\n")

      -- a buffer is a file's bytes, or those of the standard input for a dash, and is printed as it is
      output, errors, code = run("preset_test.lua", { "--call", echo .. ".bytes", "ignore.bytes" })
      test.match({ output, errors, code }, { bytes, "", 0 }, echo .. ": the bytes of a file")
      output, errors, code = run("preset_test.lua", { "--call", echo .. ".bytes", "-" }, bytes)
      test.match({ output, errors, code }, { bytes, "", 0 }, echo .. ": the bytes of the standard input")
    end

    os.remove(place .. "ignore.bytes")
    local output, errors, code = run("preset_test.lua", { "--call", "echo.bytes", "ignore.bytes" })
    local why = "OpenECS: the argument 'bytes' of 'echo.bytes' is the path of a file, or - for the standard input: "
    test.match({ output, errors:sub(1, #why), code }, { "", why, 2 }, "a file that is not there")

    -- a value takes a table, a text in quotes, a number, true or false as a preset writes them, and any other text is itself, such as a date
    call("preset_test.lua", { "echo.list", "42", '"42"', "-0.5", "0x10", "false", " { 1 }", "2026-12-25", "+90 212", "'tis", "" },
      [[{ 42, "42", -0.5, 16, false, { 1 }, "2026-12-25", "+90 212", "'tis", "" }]] .. "\n")
    call("preset_test.lua", { "echo.list", "nil" }, "{}\n")

    -- a function of a plugin that the tool does not load, and paths, which start at the folder of the call
    local full = (place:gsub("\\", "/"))
    call("preset.lua", { "echo.path", "notes/../../notes.txt" }, full:gsub("c20_outside/$", "notes.txt") .. "\n")
    call("preset.lua", { "echo.path", "" }, "\n")
    call("preset.lua", { "gone.path", "" }, "", "OpenECS: no function 'gone.path' is offered outside the tool" .. HELP, 2)

    -- the files of the command line come before the call, which runs once they are opened
    output, errors, code = run("preset_test.lua", { "test_call.lua", "--call", "echo.opened" })
    test.match({ lines(output), errors, code }, { full .. "test_call.lua\n", "", 0 }, "a file that is opened before the call")

    -- the list of functions says how a call writes the bytes of a buffer
    output = lines(run("preset_test.lua", { "--services" }))
    test.match(output:match("echo%.bytes bytes\n.-\n(.-)\n"), "  bytes  file or -", "how a call writes bytes")

    -- a function that never ends its call, in a run that quits
    call("preset_test.lua", { "echo.finish", "quit" }, "", "OpenECS: the program exits before the call ends\n", 1)

    -- a tool that offers nothing says so, and prints an empty list
    output, errors, code = run("preset_call.lua", { "--services" })
    test.match({ output, lines(errors), code }, { "", "The tool offers no functions.\n", 0 }, "a tool that offers nothing")
  end,
}

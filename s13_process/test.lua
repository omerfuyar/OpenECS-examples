-- run waits for sort and gives its output, and gives a program a variable; start runs the shell beside the tool, and a timer takes its
-- output and its errors apart; both give a program's exit code; a started sort takes its input, a started program is killed, and a missing
-- one cannot start; a launched program runs on its own, and does not keep the tool's open files; the system's programs do not open a missing path

return {
  preset = "preset.lua",
  run = function(test)
    local function state()
      return test.session().workspaces[1].windows[1].panels[1].state
    end

    -- waits until the programs exited
    test.waitUntil(function() return state().code and state().sortCode and state().killed end, 5, "the programs")

    test.match(state(), { sorted = { "a", "b" }, greeting = { "hello" }, counted = 200000, lines = { "one", "two" }, errors = { "three" }, code = 3,
      runCode = 5 }, "what the programs wrote, and their exit codes")

    -- a started program's input, written and closed; a killed program; and one that cannot start
    test.match(state(), { sortedLater = { "c", "d" }, sortCode = 0, killed = true, missing = "no program 'openecs-no-such-program' is on the PATH" }, "input, kill and a missing program")

    -- a launched program runs on after a garbage collection, and writes its file; a launched program that cannot start gives false and why
    test.match(state().launched, true, "launch starts the program")
    test.waitUntil(function()
      local file = io.open(state().launchedFile, "rb")
      if file then
        file:close()
      end
      return file ~= nil
    end, 10, "the launched program ran to its end")
    os.remove(state().launchedFile)
    local launched, why = test.call("process.launch", { "openecs-no-such-program" }, "", {})
    test.match({ launched == nil, why }, { true, "no program 'openecs-no-such-program' is on the PATH" }, "launch of a missing program")

    -- a program that starts gets none of the tool's open files, which on Windows nobody could remove until the program ended
    local path = state().launchedFile .. ".open"
    local file = assert(io.open(path, "wb"))
    local long = jit.os == "Windows" and { "cmd", "/c", "ping -n 4 127.0.0.1" } or { "sleep", "3" }
    test.match(test.call("process.launch", long, "", {}), true, "a program of three seconds starts")
    file:close()
    test.match({ os.remove(path) }, { true }, "it does not keep the tool's file open")

    -- openPath and reveal hand a file or a folder to the system's own programs, which a test does not start: a path that is not there fails,
    -- with why, as a function that fails outside its caller does (OpenECS DESIGN 10.8)
    test.match({ test.call("process.openPath", "no such file.txt") }, { nil, "'no such file.txt' is not there" }, "openPath of a missing file")
    test.match({ test.call("process.reveal", "no such folder/") }, { nil, "'no such folder/' is not there" }, "reveal of a missing folder")

    -- the system knows each program that runs by its process id, and no program has one as high as the last here
    local id = test.call("process.id")
    test.match({ id > 0, test.call("process.runs", id), test.call("process.runs", 0), test.call("process.runs", 999999999) }, { true, true, false, false },
      "the programs that run")
  end,
}

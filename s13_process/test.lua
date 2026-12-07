-- run waits for sort and gives its output, and gives a program a variable; start runs the shell beside the tool, and a timer takes its output and its errors apart;
-- a started sort takes its input, a started program is killed, and a missing one cannot start; the system's programs do not open a missing
-- path
return {
  preset = "preset.lua",
  run = function(test)
    local function state()
      return test.session().workspaces[1].windows[1].panels[1].state
    end

    -- waits until the program exited, at most a few seconds
    for _ = 1, 100 do
      if state().code and state().sortCode and state().killed then
        break
      end

      test.wait(0.05)
    end

    test.match(state(), { sorted = { "a", "b" }, greeting = { "hello" }, counted = 200000, lines = { "one", "two" }, errors = { "three" }, code = 0 }, "what the programs wrote")

    -- a started program's input, written and closed; a killed program; and one that cannot start
    test.match(state(), { sortedLater = { "c", "d" }, sortCode = 0, killed = true, missing = true }, "input, kill and a missing program")

    -- openPath and reveal hand a file or a folder to the system's own programs, which a test does not start: a path that is not there fails,
    -- with why, as a function that fails outside its caller does (OpenECS DESIGN 10.8)
    test.match({ test.call("process.openPath", "no such file.txt") }, { nil, "'no such file.txt' is not there" }, "openPath of a missing file")
    test.match({ test.call("process.reveal", "no such folder/") }, { nil, "'no such folder/' is not there" }, "reveal of a missing folder")
  end,
}

-- What test_path.lua runs in an OpenECS whose PATH holds the folder my programs: a name finds the program there, on Windows without its
-- ending too, and the program gets each argument as it is
return {
  preset = "preset_nested.lua",
  run = function(test)
    local function greet(name, first, second)
      local output, code = test.call("process.run", { name, first, second }, "", {}, "")
      return { output:match("^(.-)%s*$"), code }
    end

    test.match(greet("greet", "two words", "50% off & a^b, (x) <y> !z! %PATH%"), { "[two words][50% off & a^b, (x) <y> !z! %PATH%]", 0 }, "the arguments")
    test.match(greet("greet", "", "C:\\my folder\\"), { "[][C:\\my folder\\]", 0 }, "an empty argument, and one that ends with a backslash")

    -- a batch file runs through cmd, which reads one line, so an argument of two lines would be cut
    if jit.os == "Windows" then
      test.match(greet("GREET.CMD", "whole", "name"), { "[whole][name]", 0 }, "a name with its ending, in any case")
      local output, _, why = test.call("process.run", { "greet", "one\ntwo", "" }, "", {}, "")
      test.match({ output == nil, why }, { true, "the program cannot start: a batch file takes no argument with a line break" }, "an argument of two lines")
    end
  end,
}

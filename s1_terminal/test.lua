-- typed commands run on Return, and print what they give
return {
  preset = "preset.lua",
  run = function(test)
    local function state()
      return test.session().workspaces[1].windows[1].panels[1].state
    end

    test.text("help")
    test.key("Return")
    test.match(state().output, "help, echo TEXT, bold TEXT, time, clear", "help")

    test.text("echo hello")
    test.key("Return")
    test.match(state().output, "hello", "echo")

    test.text("nope")
    test.key("Return")
    test.match(state().output, "unknown command: nope", "an unknown command")

    -- a wide character takes two cells, and its right half holds nothing
    test.text("echo 漢字ab")
    test.key("Return")
    test.match(state().cells, { "漢", "", "字", "", "a", "b" }, "the cells of wide characters")
    test.match(state().styles, { "", "", "", "", "", "" }, "the plain style")

    -- bold prints in bold
    test.text("bold hi")
    test.key("Return")
    test.match(state().cells, { "h", "i", " ", " ", " ", " " }, "the cells of bold text")
    test.match(state().styles, { "bold", "bold", "", "", "", "" }, "the bold style")

    -- a full row keeps the cursor on its last column, inside the grid
    test.match(state().edge, { 3, 0 }, "the cursor of a full row")

    -- Ctrl and + makes the font larger, so fewer columns fit; Ctrl and - makes it smaller, and Ctrl+0 sets it back
    local columns = state().columns
    test.key("Ctrl+=")
    test.match(state().size, 18, "the larger font")
    test.match(state().columns < columns, true, "fewer columns")

    -- a line that no longer fits wraps onto the next row instead of losing its end, and joins again when it fits;
    -- it fills most of a row now, however wide the window is
    local long = string.rep("wrap me ", math.floor((state().columns - 12) / 8)) .. "end"
    test.text("echo " .. long)
    test.key("Return")

    for _ = 1, 6 do
      test.key("Ctrl+=")
    end

    test.match(state().columns < #long, true, "a row narrower than the line")
    test.match(state().screen:find(long, 1, true) ~= nil, true, "the line, wrapped")

    for _ = 1, 6 do
      test.key("Ctrl+-")
    end

    test.match(state().screen:find(long, 1, true) ~= nil, true, "the line, joined again")
    test.key("Ctrl+-")
    test.key("Ctrl+-")
    test.match(state().size, 14, "the smaller font")
    test.key("Ctrl+0")
    test.match({ state().size, state().columns }, { 16, columns }, "the font size set back")

    -- more lines than fit scroll the grid: the newest are above the command line, which is put on the last row, in the order they came
    local function rows()
      local found = {}

      for row in state().screen:gmatch(string.rep(".", state().columns)) do
        found[#found + 1] = row:match("^(.-)%s*$")
      end

      return found
    end

    local function matchNewest(shown, last, message)
      test.match(shown[last], ">", message .. ": the command line")

      for i = 1, math.floor((last - 1) / 2) do
        test.match({ shown[last - 2 * i], shown[last - 2 * i + 1] }, { "> echo line " .. 41 - i, "line " .. 41 - i }, message)
      end
    end

    for i = 1, 40 do
      test.text("echo line " .. i)
      test.key("Return")
    end

    local fitting = #rows()
    matchNewest(rows(), fitting, "a grid that scrolled")

    -- a grid that scrolled keeps its newest lines in a smaller size, and gets empty rows below them when it grows again
    test.key("Ctrl+=")
    local fewer = #rows()
    test.match(fewer < fitting, true, "fewer rows")
    matchNewest(rows(), fewer, "a smaller grid that scrolled")
    test.key("Ctrl+0")
    matchNewest(rows(), fewer, "the grid's size set back")
    test.match({ #rows(), rows()[fewer + 1], rows()[fitting] }, { fitting, "", "" }, "the empty rows below")

    -- clear empties the grid, so only the command line is left on it
    test.text("clear")
    test.key("Return")
    test.match({ state().output, state().screen:match("^> %s*$") ~= nil }, { "", true }, "clear")
  end,
}

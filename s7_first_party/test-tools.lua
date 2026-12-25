-- the launcher lists a tool whose preset is in no folder of presets, such as one that --preset opened by its path, once the tool has a last
-- session, which names the preset (OpenECS DESIGN 13.7): here, the example c1_hello, whose session is in user/tools/. A preset that a name finds
-- is listed once, and one that is gone not at all

return {
  presets = "user/presets",
  tools = "user/tools",
  run = function(test)
    local function entries()
      local found = {}
      for _, entry in ipairs(test.panel(1).test.entries) do
        found[entry.title] = entry.detail
      end
      return found, #test.panel(1).test.entries
    end

    -- the tools that were used come first, each with when, and one outside the presets' folders with where it is; the last entry opens a preset
    local found, count = entries()
    test.match(count, 4, "Hello, Squares, Drawing and the way to another one")
    test.match(found.Hello:match("^used %d+%-%d+%-%d+ %d+:%d+, .*/(examples/c1_hello/)$"), "examples/c1_hello/", "Hello says when it was used and where it is")
    test.match(found.Squares:match("^used %d+%-%d+%-%d+ %d+:%d+$") ~= nil, true, "Squares, whose name finds it, says when")
    test.match({ test.panel(1).test.entries[3], test.panel(1).test.entries[4] }, { { title = "Drawing", detail = "drawing" }, { title = "Open a preset…" } },
      "a tool that was never used follows, then the way to another one")

    -- a search finds the tool by its folder too, and a click opens it by its path, which a test does not
    test.key("Ctrl+F")
    test.text("c1_hello")
    found, count = entries()
    test.match({ count, found.Hello ~= nil }, { 1, true }, "the search finds it by its folder")
    test.key("Return")
    test.match(test.panel(1).test.failure:match("^The preset '.*examples/c1_hello/preset%.lua' is not opened %(.+%)%.$") ~= nil, true, "Return opens it by its path")
  end,
}

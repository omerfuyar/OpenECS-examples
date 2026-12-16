-- the viewer shows each file in its language, and highlight gives the kinds of a line of C and of GLSL in order; Right on the selector shows the next file
return {
  preset = "preset.lua",
  run = function(test)
    -- syntax registers a kind of fs's for each language, which a viewer shows as text (OpenECS-std DESIGN 10)
    test.match({ test.call("fs.kindOf", "sample.h"), test.call("fs.kindOf", "sample.lua"), test.call("fs.kindOf", "sample.json"), test.call("fs.kindOf", "sample.frag") },
      { { name = "syntax.c", view = "text" }, { name = "syntax.lua", view = "text" }, { name = "syntax.json", view = "text" }, { name = "syntax.glsl", view = "text" } },
      "syntax's kinds")
    local function state()
      return test.session().workspaces[1].windows[1].panels[1].state
    end

    test.match(state(), {
      name = "sample.c",
      language = "c",
      lines = 18,
      languages = { "c", "lua", "json", "glsl" },
      -- int main(void) { return 0; } // done: the grammar's query leaves brackets out
      kinds = { "type", "function", "type", "keyword", "number", "punctuation", "comment" },
      -- uniform vec4 tint; // a colour: GLSL's qualifiers show as types
      glslKinds = { "type", "type", "punctuation", "comment" },
    }, "the C sample")

    -- Tab gives the selector the keys, and Right chooses the next file
    test.key("Tab")
    test.key("Right")
    test.match(state(), { name = "init.lua", language = "lua" }, "the viewer's own code")
    test.key("Right")
    test.match(state(), { name = "sample.json", language = "json", lines = 8 }, "the JSON sample")
    test.key("Right")
    test.match(state(), { name = "sample.glsl", language = "glsl", lines = 17 }, "the GLSL sample")
  end,
}

-- An agent uses the two tools as any does: it asks what there is, calls functions, looks at a picture and reads files (OpenECS-std DESIGN 36)

local checks = dofile("examples/s28_mcp/checks.lua")

-- a field of the area to paint
local AREA = { type = "integer" }

return {
  preset = "preset_test.lua",
  run = function(test)
    for preset, plugin in pairs({ ["preset.lua"] = "pixels", ["preset_c.lua"] = "pixels_c" }) do
      local agent = checks.start(test, preset)

      -- what the server is, before anything else
      local found = assert(agent.ask("server/discover"))
      test.match(found, { supportedVersions = { "2026-07-28" }, capabilities = { tools = {}, resources = {} }, ttlMs = 0, cacheScope = "private" }, "what the server is")
      test.match(found.instructions:find("^Paint a picture of 8 by 8 pixels"), 1, "the instructions")

      -- the functions, by their names with _ in place of the point, with what they take and give
      local listed = assert(agent.ask("tools/list")).tools
      test.match(listed, {
        {
          name = plugin .. "_count",
          description = "Counts the pixels of each colour\nGives result: The number of pixels, by the colour",
          inputSchema = { type = "object", properties = {}, additionalProperties = false },
          outputSchema = { type = "object", properties = { result = { description = "The number of pixels, by the colour" } }, additionalProperties = false },
        },
        {
          name = plugin .. "_paint",
          description = "Paints a rectangle of the picture in one colour",
          inputSchema = {
            type = "object",
            required = { "area", "color" },
            properties = {
              area = {
                type = "object",
                description = "Its place and size, in pixels",
                required = { "x", "y", "width", "height" },
                properties = { x = AREA, y = AREA, width = AREA, height = AREA },
                additionalProperties = false,
              },
              color = { type = "string", description = "Such as #53A548" },
            },
          },
        },
        { name = plugin .. "_show", description = "Shows the picture, larger than it is" },
      }, "the tools")
      test.match({ listed[2].outputSchema == nil, listed[3].outputSchema == nil }, { true, true }, "no schema for nothing, and for bytes")

      -- calls: one that gives nothing, one that gives data, and one that fails, which the agent reads
      test.match(agent.call(plugin .. "_paint", { area = { x = 0, y = 0, width = 8, height = 3 }, color = "#4C9EEB" }), { content = { { type = "text", text = "Done." } } }, "a call")
      test.match(agent.call(plugin .. "_count"), {
        content = { { type = "text", text = '{"#4C9EEB":24,"#FFFFFF":40}' } },
        structuredContent = { result = { ["#4C9EEB"] = 24, ["#FFFFFF"] = 40 } },
      }, "a call that gives data")
      test.match(agent.call(plugin .. "_paint", { area = { x = 7, y = 0, width = 2, height = 1 }, color = "#000000" }), {
        isError = true,
        content = { { type = "text", text = "the picture has 8 by 8 pixels, from 0 to 7" } },
      }, "a call that fails")
      test.match(agent.call(plugin .. "_paint", { color = "#000000" }), {
        isError = true,
        content = { { text = ("'%s.paint' needs the argument 'area', of the type %s.area"):format(plugin, plugin) } },
      }, "a call without an argument")

      -- a picture is one to the agent too: a PNG file of 128 by 128 pixels in base64
      local shown = agent.call(plugin .. "_show")
      test.match({ shown.content, shown.structuredContent == nil }, { { { type = "image", mimeType = "image/png" } }, true }, "a call that gives a picture")
      local picture = assert(test.call("parse.base64.read", shown.content[1].data))
      test.match({ picture:sub(1, 8), picture:sub(17, 24) }, { "\x89PNG\r\n\x1a\n", "\0\0\0\x80\0\0\0\x80" }, "the picture")

      -- the preset's files, one with a blank in its name
      local files = assert(agent.ask("resources/list")).resources
      test.match(files, { { name = "palette.csv", mimeType = "text/csv", size = test.call("fs.info", "examples/s28_mcp/palette.csv").size }, { name = "a picture.png", mimeType = "image/png" } }, "the files")
      test.match(files[2].uri:find("^file:///.*/examples/s28_mcp/a%%20picture%.png$"), 1, "an address")
      local read = assert(agent.ask("resources/read", { uri = files[1].uri })).contents
      test.match({ #read, read[1].uri, (read[1].text:find("^name,color\r?\n")) }, { 1, files[1].uri, 1 }, "a text")
      local bytes = assert(test.call("parse.base64.read", assert(agent.ask("resources/read", { uri = files[2].uri })).contents[1].blob))
      test.match(bytes, (test.call("fs.read", "examples/s28_mcp/a picture.png")), "a file's bytes")

      -- the program ends with its input
      test.match((agent.finish(true)), 0, "the end of the tool")
      test.match(agent.lines, {}, "nothing more is said")
    end
  end,
}

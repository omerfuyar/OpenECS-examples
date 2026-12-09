-- each panel writes its table in its format, reads the text back and writes it again, which gives the same text
return {
  preset = "preset.lua",
  run = function(test)
    -- parse registers the data files it reads as a kind of fs's, which a viewer shows as text (OpenECS-std DESIGN 10)
    test.match(test.call("fs.kindOf", "settings.toml"), { name = "parse", label = "Data", view = "text" }, "parse's kind")
    local panels = test.session().workspaces[1].windows[1].panels

    test.match(panels, {
      {
        state = {
          format = "Json",
          same = true,
          text = '{\n    "dark": true,\n    "name": "Paint",\n    "scale": 1.5,\n    "size": {\n        "height": 600,\n        "width": 800\n    },\n'
            .. '    "tools": [\n        "brush",\n        "eraser"\n    ]\n}',
          -- the trailing comma is allowed; the second } is not
          problem = "JSON, at line 1, column 21: unexpected content after document",
          deep = "JSON: lists and objects nest deeper than 512",
          broken = {
            Toml = "TOML: (line 1) missing value",
            Ini = "INI, at line 1: a section's line ends with ]",
            Env = ".env, at line 1: the value's quote is not closed",
            Csv = "CSV, at line 2: the field's quote is not closed",
            Xml = "XML, at line 2, column 10: </map> closes <layer>",
          },
          map = {
            name = "map",
            attributes = { version = "1.10", width = "2" },
            children = {
              { name = "tileset", attributes = { firstgid = "1", source = "terrain.tsx" }, children = {} },
              { name = "properties", children = { { name = "property", attributes = { name = "title", value = "<Coin & Rün>" } } } },
              { name = "layer", children = { { name = "data", attributes = { encoding = "csv" }, children = { "\n1,2\n" } } } },
              { name = "script", children = { "if a < b then A" } },
            },
          },
        },
      },
      { state = { format = "Toml", same = true, text = 'dark = true\nname = "Paint"\nscale = 1.5\ntools = ["brush", "eraser"]\n\n[size]\nheight = 600\nwidth = 800\n' } },
      { state = { format = "Ini", same = true, text = "name = Paint\n\n[size]\nheight = 600\nwidth = 800\n" } },
      { state = { format = "Env", same = true, text = 'GREETING="Hello, world"\nNAME=Paint\n' } },
      { state = { format = "Csv", same = true, text = 'tool,key\nbrush,B\n"eraser, soft",E\n' } },
      {
        state = {
          format = "Xml",
          same = true,
          text = '<?xml version="1.0" encoding="UTF-8"?>\n<map height="2" version="1.10" width="2">\n    <layer name="Ground &amp; sky">\n'
            .. '        <data encoding="csv">1,2,\n3,4</data>\n    </layer>\n    <objectgroup/>\n</map>\n',
        },
      },
    }, "the panels' texts")
  end,
}

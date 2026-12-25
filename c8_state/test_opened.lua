-- OpenECS keeps when each preset's tool was opened last, and a preset that no name finds is in its list from then on, until it is forgotten; one
-- whose file is gone is left out (OpenECS DESIGN 13.7). The field opened stands for what the user opened, with paths that start at this file,
-- and the test's own tool joins it at its start

return {
  preset = "preset_opened.lua",
  presets = "../s7_first_party/user/presets",
  opened = { ["../c1_hello/preset.lua"] = 1766650000, ["../c2_native/preset.lua"] = 1766640000, ["gone/preset.lua"] = 1766660000, squares = 1766630000 },
  run = function(test)
    -- the presets of a panel's rows, those with a path by their folder and file
    local function shown(id)
      local names = {}

      for i, row in ipairs(test.panel(id).test.rows) do
        names[i] = row.name:match("[^/]+/[^/]+$") or row.name
      end

      return names
    end

    -- clicks the × of a panel's row
    local function forget(id, index)
      local panel, rect = test.rect(id), test.panel(id).test.rows[index].forget
      test.click(panel.x + rect.x + rect.width / 2, panel.y + rect.y + rect.height / 2)
      test.wait() -- a panel in C takes the click as it draws next
    end

    local ALL = { "c8_state/preset_opened.lua", "c1_hello/preset.lua", "c2_native/preset.lua", "squares" }

    for id, language in ipairs({ "Lua", "C" }) do
      test.match(shown(id), ALL, "what was opened, the last one first, in " .. language)
    end

    -- each panel forgets one: C the last row, so the others keep their places, as a panel reads the list again at each draw
    forget(2, 4)
    test.match(shown(2), { ALL[1], ALL[2], ALL[3] }, "after C forgot one that a name finds")
    forget(1, 2)
    test.match(shown(1), { ALL[1], ALL[3] }, "after Lua forgot one that no name finds")
    test.match({ test.panel(1).test.why == nil, test.panel(2).test.why }, { true, "" }, "both could")
  end,
}

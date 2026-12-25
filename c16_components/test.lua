-- the counters in Lua, on workspace 1, pass the checks that the C plugin passes too; then what only Lua's counters show: a section's body that
-- is a function is not built while the section is closed, ui.state's onUnmount runs when a counter goes, and persist saves the state with the
-- panel

local checks = dofile(debug.getinfo(1, "S").source:match("^@(.*[/\\])") .. "checks.lua")

-- ui's props are listed in three places, which must agree (std DESIGN 5): PROPS in parts/base.lua, the one that Lua's elements and C's
-- descriptions are checked against; the fields of types.lua's Props classes and ui.Style, which a code editor reads; and the props that
-- header.h's Ui_WriteProps gives Lua, which a plugin in C can set. ui.Styles in types.lua names each of base.lua's styles. up is the
-- disclosure's own, which ui sets for a table's sort arrow, so neither types.lua nor C gives it
local function propsAgree(folder)
  local function read(path)
    local file = assert(io.open(folder .. path, "rb"), "ui's " .. path)
    local text = file:read("a")
    file:close()
    -- a checkout on Windows may end its lines with \r\n
    return (text:gsub("\r\n", "\n"))
  end
  local base, types, header = read("parts/base.lua"), read("types.lua"), read("header.h")
  local INTERNAL = { up = true }
  local props = {}
  for kind, body in assert(base:match("for kind, names in pairs(%b())"), "base.lua's PROPS"):gmatch("(%a+) = (.-),\n") do
    for text in body:gmatch('"([^"]*)"') do
      for name in text:gmatch("%S+") do
        props[name] = kind
      end
    end
  end
  local styles = {}
  for name in assert(base:match("local styles = (%b{})"), "base.lua's styles"):gmatch("\n%s*(%a+) = {") do
    styles[name] = true
  end
  local inC = {}
  local writer = assert(header:match("Ui_WriteProps%(ECSValue %*table, const UiProps %*props.-\n}\n"), "header.h's Ui_WriteProps")
  for name in writer:gmatch('Ui_Set%a+%(table, "(%w+)"') do
    inC[name] = true
  end
  for name in header:gmatch('{"(%w+)", props%->') do
    inC[name] = true
  end
  for name in header:gmatch('props%->%w+ != nullptr %? Ui_SetTable%(%w+, "(%w+)"') do
    inC[name] = true
  end
  local typed, styleTyped, class = {}, {}, nil
  for line in types:gmatch("[^\n]*") do
    class = line:match("^%-%-%-@class ([%w%.]+)") or class
    local field = line:match("^%-%-%-@field (%w+)")
    if field and class and (class:match("Props$") or class == "ui.Style") then
      typed[field] = class
    elseif field and class == "ui.Styles" then
      styleTyped[field] = true
    end
  end
  local wrong = {}
  for name, kind in pairs(props) do
    if not typed[name] and not INTERNAL[name] then
      wrong[#wrong + 1] = "types.lua lacks " .. name
    end
    if kind ~= "lua" and not inC[name] then
      wrong[#wrong + 1] = "header.h lacks " .. name
    end
  end
  for name, where in pairs(typed) do
    if not props[name] then
      wrong[#wrong + 1] = where .. " has " .. name .. ", which PROPS lacks"
    end
  end
  for name in pairs(inC) do
    if not props[name] then
      wrong[#wrong + 1] = "header.h has " .. name .. ", which PROPS lacks"
    end
  end
  for name in pairs(styles) do
    if not styleTyped[name] then
      wrong[#wrong + 1] = "ui.Styles lacks " .. name
    end
  end
  table.sort(wrong)
  assert(#wrong == 0, "ui's lists of props disagree:\n" .. table.concat(wrong, "\n"))
end

return {
  preset = "preset.lua",
  run = function(test)
    propsAgree(debug.getinfo(1, "S").source:match("^@(.*[/\\])") .. "../../plugins/ui/")
    local panel = test.rect(1)

    -- what the session keeps of the panel, ui's part alone, as the panel saves nothing of its own, and what a test reads of it
    local function saved()
      return test.session().workspaces[1].windows[1].panels[1].state or {}
    end

    local function state()
      return test.panel(1).test
    end

    local function at(id)
      local rect = state().rects[id]
      return panel.x + rect.x + rect.width / 2, panel.y + rect.y + rect.height / 2
    end

    -- ui.state with persist puts each counter's state in ui's part of the saved state, by the scope and the key
    checks(test, 1, function(name)
      local states = saved().ui and saved().ui.states or {}
      return states[name .. ".count"] and states[name .. ".count"].value or 0
    end)
    local unmounted = state().unmounted
    table.sort(unmounted)
    test.match(unmounted, { "second", "third" }, "onUnmount runs once for each counter that goes, and not when a section hides one")

    -- a closed section builds nothing: its body function is called again only once it opens
    test.click(at("first.card:heading"))
    test.match(state().rects["first.add"], nil, "the first counter is closed")
    local built = state().built.first
    test.click(at("locked"))
    test.click(at("locked"))
    test.match(state().built.first, built, "a closed section's body is not built")
    test.click(at("first.card:heading"))
    test.match(state().built.first > built, true, "an opened section builds its body")
    test.match(saved().ui.states["first.count"].value, 2, "the first counter kept its number while closed")

    -- a tree in a component, in a section's body: it shows its first names, and once it is scrolled to its end, its last ones
    local function own(id)
      return state().ownRects["names.tree" .. id]
    end

    test.match({ own(":name1") ~= nil, own(":name100") == nil }, { true, true }, "the first names")
    local tree = own("")
    for _ = 1, 40 do
      test.wheel(panel.x + tree.x + 20, panel.y + tree.y + 20, -3)
    end
    test.match({ own(":name1") == nil, own(":name100") ~= nil }, { true, true }, "the last names")
  end,
}

-- the settings window changes the theme: "system" follows the system, and a theme's name chooses it; the colours follow it

local LIGHT_BACKGROUND = "#B7B7B7"
-- errors and warnings have colours of their own, readable on each theme's panels
local DARK_ERROR, DARK_WARNING = "#F1777D", "#E5C07B"
local LIGHT_ERROR, LIGHT_WARNING = "#A1231B", "#7A5200"

-- every text can be read on what a panel or a menu draws behind it: the least contrast that WCAG gives for small text, and more in the
-- themes of high contrast
local TEXTS = { "Text", "TextDim", "Accent", "Error", "Warning", "Info" }
local BACKGROUNDS = { "Panel", "Card", "Field", "Overlay", "Hover", "Selected" }

-- the luminance of a colour of the theme, from 0 for black to 1 for white
local function luminance(test, name)
  local red, green, blue = test.setting("ecs.color" .. name):match("^#(%x%x)(%x%x)(%x%x)")
  local function linear(hex)
    local value = tonumber(hex, 16) / 255
    return value <= 0.03928 and value / 12.92 or ((value + 0.055) / 1.055) ^ 2.4
  end
  return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
end

local function checkContrasts(test, theme)
  local function check(text, background, least)
    local a, b = luminance(test, text), luminance(test, background)
    local contrast = (math.max(a, b) + 0.05) / (math.min(a, b) + 0.05)
    assert(contrast >= least, ("%s: %s on %s has a contrast of %.2f, less than %.1f"):format(theme, text, background, contrast, least))
  end
  local least = theme:find("^highContrast") and 7 or 4.5
  for _, background in ipairs(BACKGROUNDS) do
    for _, text in ipairs(TEXTS) do
      check(text, background, least)
    end
  end
  -- the title bar, where the hint and an entry that cannot be used are dim
  check("Text", "Background", least)
  check("TextDim", "Background", least)
  check("Text", "Panel", 7)
  for _, background in ipairs({ "TabShown", "Button", "ButtonHover" }) do
    check("Text", background, 4.5)
  end
end

-- the settings window's panel, if it is open
local function window(test)
  for _, panel in ipairs(test.session().workspaces[1].windows[1].panels or {}) do
    if panel.type == "settings.window" then
      return panel
    end
  end
end

return {
  preset = "preset.lua",
  run = function(test)
    test.match(test.setting("ecs.theme"), "system", "the theme at start")
    test.match({ test.setting("ecs.colorError"), test.setting("ecs.colorWarning") }, { DARK_ERROR, DARK_WARNING }, "the dark theme's error and warning")
    test.match({
      test.setting("ecs.colorCard") ~= test.setting("ecs.colorPanel"),
      test.setting("ecs.colorCard") ~= test.setting("ecs.colorHover"),
    }, { true, true }, "dark card differs from panel and hover")

    test.key("Alt+W")
    test.key(",")

    for _ = 1, 100 do
      local selected = window(test).state.selected

      if selected == "ecs.theme" then
        break
      end

      test.key(selected < "ecs.theme" and "Down" or "Up")
    end

    -- Right steps a choice forward: system first, then the themes by name
    local function stepTo(name)
      for _ = 1, 20 do
        test.key("Right")
        if test.setting("ecs.theme") == name then
          return
        end
      end
      error("no theme " .. name)
    end
    test.key("Right")
    test.match(test.setting("ecs.theme"), "dark", "the first theme after system")
    stepTo("light")
    test.match(test.setting("ecs.colorBackground"), LIGHT_BACKGROUND, "the light theme's background")
    test.match({ test.setting("ecs.colorError"), test.setting("ecs.colorWarning") }, { LIGHT_ERROR, LIGHT_WARNING }, "the light theme's error and warning")
    test.match({
      test.setting("ecs.colorCard") ~= test.setting("ecs.colorPanel"),
      test.setting("ecs.colorCard") ~= test.setting("ecs.colorHover"),
    }, { true, true }, "light card differs from panel and hover")
    -- the core ships other themes too, each a choice of its own, such as high contrast for dark
    stepTo("highContrastDark")
    test.match({ test.setting("ecs.colorBackground"), test.setting("ecs.colorText"), test.setting("ecs.colorAccent") }, { "#000000", "#FFFFFF", "#FFE14D" },
      "the dark theme of high contrast")
    -- a preset may also declare themes of its own in themes
    stepTo("studio")
    test.match(test.setting("ecs.colorAccent"), "#EC5AA4", "the preset's own theme")

    -- every theme that the core ships
    local themes = 0
    for _ = 1, 30 do
      test.key("Left")
      local theme = test.setting("ecs.theme")
      if theme == "system" then
        break
      end
      checkContrasts(test, theme)
      themes += 1
    end
    test.match(themes, 11, "the core's themes, which are before studio by name")
  end,
}

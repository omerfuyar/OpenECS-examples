-- A gallery of its own files, built on the viewer: the viewer plugin shows a file as what it is, with the standard loaders, so the gallery only names the file. An image fills the panel, a sound gets Play and Stop, a text shows in syntax's colours with its lines' numbers, a palette shows in the gallery's own view and a dump in bytes_c's; a line too long for the panel, as this one, wraps, and each row after its first shows a dim mark where a number would be.

local ecs = require("ecs")
local fs = require("fs")
local ui = require("ui")
local viewer = require("viewer")

local FILES = { "halves.png", "click.wav", "init.lua", "colors.palette", "sample.dump" }
local shown = 0

local function step(by)
  shown = (shown + by - 1) % #FILES + 1
  -- open shows the file in the viewer that shows it, or in the first one open, or in a new one
  viewer.open(ecs.plugin.folder .. FILES[shown])
end

local function next()
  step(1)
end

-- a slideshow shows the next file every second while its setting is true; the title bar's button shows it on then
local slideshow

ecs.setting.declare({
  name = "slideshow",
  type = "bool",
  description = "Show the next file every second",
  default = false,
  changed = function()
    if slideshow then
      slideshow:stop()
      slideshow = nil
    end
    if ecs.setting.get("gallery.slideshow") then
      slideshow = ecs.timer.start(1, true, next)
    end
  end,
})

ecs.service.register({
  next = { sig = "void()", doc = "Next File", fn = next },
  previous = { sig = "void()", doc = "Previous File", fn = function() step(-1) end },
  -- the test stops bytes_c, whose view goes with it, and starts it again
  stopBytes = { sig = "void()", doc = "Disable the bytes_c plugin", fn = function() ecs.plugins.disable("bytes_c") end },
  startBytes = { sig = "void()", doc = "Enable the bytes_c plugin", fn = function() ecs.plugins.enable("bytes_c") end },
  -- a name that another view has is a mistake, as the viewer would not know which of the two to show
  takeImage = { sig = "void()", doc = "Try to register a second view named image", fn = function()
    viewer.registerView("image", function() return false end, function() end)
  end },
  -- a view without load and view takes the one of its name out
  forgetPalette = { sig = "void()", doc = "Take the palette's view out", fn = function() viewer.registerView("palette") end },
  -- setForRun starts and stops the slideshow for this run only, so the next start shows it stopped
  slideshow = {
    sig = "void()",
    doc = "Start or stop the slideshow",
    fn = function()
      ecs.setting.setForRun("gallery.slideshow", not ecs.setting.get("gallery.slideshow"))
    end,
  },
})

-- a view of its own, registered from Lua, as ../bytes_c registers one from C: a palette, a text of one colour on each line, as #RRGGBB, shows a
-- swatch of each; a line may name a PNG file beside the palette, such as the picture that the colours are from, which shows among them, as it is
-- on disk at each show (OpenECS-std DESIGN 5). The kind of its files names the view, and the view goes when the gallery stops (OpenECS-std DESIGN 30)
fs.registerKind({ name = "gallery", label = "Palette", extensions = { "palette" }, icon = "fileData", view = "palette" }, nil, nil)

viewer.registerView("palette", function(path)
  local text, err = fs.read(path)
  if not text then
    return nil, ecs.fail(err)
  end
  local palette = { count = 0 }
  for line in text:gmatch("[^\r\n]+") do
    local color, picture = line:match("^#%x%x%x%x%x%x"), line:match("^[^/\\]+%.png$")
    palette[#palette + 1] = color or picture and path:gsub("[^/\\]*$", "") .. picture
    palette.count += color and 1 or 0
  end
  -- a palette without colours is not shown as one, so the viewer shows its size
  return palette.count > 0 and palette or false
end, function(palette)
  local swatches = {}
  for i, item in ipairs(palette) do
    swatches[i] = item:sub(1, 1) == "#" and ui.column({ width = 48, height = 48, background = item }, {}) or ui.image(item, { width = 48, height = 48 })
  end
  return ui.row({ gap = 8 }, swatches)
end, nil, function(palette)
  return ("%d colours"):format(palette.count)
end)

-- the tool's own buttons in the title bar, after the core's menus: a label may be a symbol, and the slideshow's button shows on while
-- it runs
ecs.menu.add("ecs.titleBar", { "gallery.previous", label = "\u{25C0}", order = 10 })
ecs.menu.add("ecs.titleBar", { "gallery.next", label = "\u{25B6}", order = 20 })
ecs.menu.add("ecs.titleBar", { "gallery.slideshow", label = "Slideshow", order = 30, checked = function()
  return ecs.setting.get("gallery.slideshow") == true
end })

-- the first file shows once the layout's panels exist, when the tool has started
ecs.timer.start(0, false, next)

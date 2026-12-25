-- A small picture that an agent paints and looks at. Its functions are offered outside the tool (OpenECS DESIGN 10.12), and that is all it does: the mcp
-- plugin serves whatever a tool offers, and a script calls the same functions with --call.
--
-- An agent chooses a function by its description and fills in what it takes by theirs, so each says what it needs to know, and why a call failed.

local ecs = require("ecs")
local draw = require("draw")
local image = require("image")

local SIZE = 8 -- the picture's width and height
local SCALE = 16 -- how large show makes each pixel, as an agent sees little in a picture of 8 by 8

local colors = {} -- each pixel's, row after row

for i = 1, SIZE * SIZE do
  colors[i] = "#FFFFFF"
end

-- a rectangle, which a call gives as a table of its fields
ecs.struct.register("area", "int x, int y, int width, int height")

local function paint(area, color)
  if area.x < 0 or area.y < 0 or area.width < 1 or area.height < 1 or area.x + area.width > SIZE or area.y + area.height > SIZE then
    return ecs.fail(("the picture has %d by %d pixels, from 0 to %d"):format(SIZE, SIZE, SIZE - 1))
  end

  for y = area.y, area.y + area.height - 1 do
    for x = area.x, area.x + area.width - 1 do
      colors[y * SIZE + x + 1] = color
    end
  end
end

-- how many pixels each colour has; the signature says that the value is a table
local function count()
  local counts = {}

  for _, color in ipairs(colors) do
    counts[color] = (counts[color] or 0) + 1
  end

  return counts
end

-- the picture as a PNG file's bytes, which an agent sees as a picture
local function show()
  local pixels = {}

  for y = 0, SIZE * SCALE - 1 do
    for x = 0, SIZE * SCALE - 1 do
      local color = colors[math.floor(y / SCALE) * SIZE + math.floor(x / SCALE) + 1]
      local red, green, blue = color:match("^#(%x%x)(%x%x)(%x%x)")
      pixels[#pixels + 1] = string.char(tonumber(blue, 16), tonumber(green, 16), tonumber(red, 16), 255) -- ARGB, its lowest byte first
    end
  end

  local picture, why = draw.newImage(SIZE * SCALE, SIZE * SCALE, table.concat(pixels))

  if not picture then
    return nil, why
  end

  return image.encode(picture, "png")
end

ecs.service.register({
  paint = {
    sig = "void(struct<pixels.area> area, color color, out string error)",
    doc = "Paints a rectangle of the picture in one colour\n@param area Its place and size, in pixels\n@param color Such as #53A548",
    outside = true,
    fn = paint,
  },
  count = {
    sig = "value<table>()",
    doc = "Counts the pixels of each colour\n@return The number of pixels, by the colour",
    outside = true,
    fn = count,
  },
  show = {
    sig = "buffer(out string error)",
    doc = "Shows the picture, larger than it is",
    outside = true,
    fn = show,
  },
})

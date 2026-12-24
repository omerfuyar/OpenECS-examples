-- A cube's edges, turned and seen in perspective: the cglm standard plugin makes the matrices, with cglm's functions, and the draw plugin draws the lines.
-- cglm's vectors, quaternions and matrices are structs (c14_structs): a vector is cdata with the fields x, y and z, and a matrix cdata of 16 numbers, column by column.
-- Its functions are named as cglm's, without glm_: glm_mat4_mul is cglm.mat4Mul, so cglm's documentation tells what each does.
-- The functions about a struct are its methods too, and some are operators: m1 * m2 is cglm.mat4Mul(m1, m2), and q:mat4() is cglm.quatMat4(q).

local ecs = require("ecs")
local ffi = require("ffi")
local cglm = require("cglm")
local draw = require("draw")

-- the cube's corners, from -1 to 1 on each axis, and its twelve edges as pairs of corners from 0, which draw.lines takes as 32-bit integers
local CORNERS = {}

for i = 0, 7 do
  CORNERS[i + 1] = cglm.vec3(i & 1 == 0 and -1 or 1, i & 2 == 0 and -1 or 1, i & 4 == 0 and -1 or 1)
end

local EDGES = ffi.new("uint32_t[24]", 0, 1, 2, 3, 4, 5, 6, 7, 0, 2, 1, 3, 4, 6, 5, 7, 0, 4, 1, 5, 2, 6, 3, 7)

local UP = cglm.vec3(0, 1, 0)

-- the camera stands up and in front, and looks at the cube's centre; the view is square, so the cube keeps its shape in any panel
local CAMERA = cglm.lookat(cglm.vec3(0, 2, 5), cglm.vec3(0, 0, 0), UP)
local PROJECTION = cglm.perspective(math.rad(45), 1, 0.1, 50)

-- the matrix that takes a corner to the view: it turns the cube around the vertical axis and leans it, then the camera and the perspective see it.
-- m1 * m2 does m2, then m1, so the matrices read from the last one done
local function matrixAt(turn)
  local model = cglm.rotateMake(turn, UP) * cglm.rotateMake(0.4, cglm.vec3(1, 0, 0))
  return PROJECTION * CAMERA * model
end

-- a corner in a view from 0 to 1 each way, from its bottom left, as cglm's project gives it
local UNIT = cglm.vec4(0, 0, 1, 1)

local function project(matrix, corner)
  local point = cglm.project(corner, matrix, UNIT)
  return point.x, point.y
end

-- each panel's state is an object of Cube, whose functions are methods
local Cube = {}
Cube.__index = Cube

function Cube.create(panel)
  return setmetatable({ panel = panel, turn = 0.6, turning = false, drawn = 0 }, Cube)
end

function Cube:draw(surface)
  self.drawn += 1
  local width, height = surface.width / surface.scale, surface.height / surface.scale
  draw.fill(surface, 0, 0, width, height, "#101418")

  -- the square view in the middle of the panel, whose y goes down
  local side = math.min(width, height)
  local left, top = (width - side) / 2, (height - side) / 2
  local matrix = matrixAt(self.turn)
  local points = ffi.new("float[?]", #CORNERS * 2)

  for i, corner in ipairs(CORNERS) do
    local x, y = project(matrix, corner)
    points[i * 2 - 2], points[i * 2 - 1] = left + x * side, top + (1 - y) * side
  end

  draw.lines(surface, points, EDGES, 2, "accent")
end

-- a drag across turns the cube, past the screen's edges too, as the pointer is locked to the panel meanwhile. Where it cannot be locked, the cube turns up to them
function Cube:event(event)
  if event.type == "pointerDown" and event.button == 1 then
    self.turning = true
    self.panel:lockPointer()
  elseif event.type == "pointerUp" then
    self.turning = false
    self.panel:unlockPointer()
  elseif event.type == "pointerUnlocked" then
    self.turning = false
  elseif event.type == "pointerMove" and self.turning then
    self.turn += event.moveX * 0.01
    self.panel:redraw()
  end
end

-- what the test checks: the turn, where the last corner is in the view, and results that cglm must give
function Cube:saveState()
  local x, y = project(matrixAt(self.turn), CORNERS[8])
  local axis = cglm.vec3(1, 2, 3):normalize()
  local point = cglm.vec3(4, -1, 2)

  -- the largest difference between the fields of two structs of a type, or from 0 without a second
  local function difference(a, b)
    local largest = 0

    for key, value in pairs(a) do
      largest = math.max(largest, math.abs(value - (b and b[key] or 0)))
    end

    return largest
  end

  local matrix = matrixAt(self.turn)
  local half = cglm.quatv(0, UP):slerp(cglm.quatv(1, UP), 0.5)
  local double = cglm.scaleMake(cglm.vec3(2, 2, 2))

  return {
    turn = self.turn,
    drawn = self.drawn,
    corner = { x = x, y = y },
    checks = {
      -- a matrix times its inverse changes nothing, and a matrix without an inverse gives zeros
      inverse = difference(matrix * matrix:inv(), cglm.mat4Identity()),
      singular = difference(cglm.scaleMake(cglm.vec3(1, 0, 1)):inv()),
      -- a quaternion turns as the matrix of the same axis and angle does
      quaternion = difference(cglm.quatv(0.7, axis):mat4(), cglm.rotateMake(0.7, axis)),
      rotatev = difference(cglm.quatv(0.7, axis):rotatev(point), cglm.rotateMake(0.7, axis):mulv3(point, 0)),
      -- halfway between no turn and a turn of 1 is a turn of 0.5
      slerp = difference(half, cglm.quatv(0.5, UP)),
      -- the camera sees the cube's centre straight ahead, at its distance
      camera = difference(CAMERA:mulv3(cglm.vec3(0, 0, 0), 1), cglm.vec3(0, 0, -math.sqrt(29))),
      -- a translation moves a point, and translate moves before what its matrix does
      translation = difference(cglm.translateMake(cglm.vec3(1, 2, 3)):mulv3(cglm.vec3(1, 1, 1), 1), cglm.vec3(2, 3, 4)),
      translate = difference(double:translate(cglm.vec3(1, 2, 3)), double * cglm.translateMake(cglm.vec3(1, 2, 3))),
      -- vectors add, subtract and scale with operators
      sum = difference(cglm.vec3(1, 2, 3) + cglm.vec3(1, 1, 1) * 2 - cglm.vec3(0, 0, 1), cglm.vec3(3, 4, 4)),
      cross = difference(cglm.vec3(1, 0, 0):cross(cglm.vec3(0, 1, 0)), cglm.vec3(0, 0, 1)),
      -- Perlin noise is 0 at whole points
      noise = math.abs(cglm.perlinVec3(cglm.vec3(1, 2, 3))),
      length = cglm.vec3(3, 4, 0):norm(),
    },
  }
end

ecs.panel.registerType({
  name = "panel",
  title = "Cube",

  create = Cube.create,

  draw = Cube.draw,

  event = Cube.event,

  saveState = Cube.saveState,
})

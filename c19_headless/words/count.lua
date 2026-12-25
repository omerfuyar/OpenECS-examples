-- A worker's script, which counts on a thread of its own (OpenECS DESIGN 3.4). It gets the file's path as its ..., and what it returns goes to the
-- plugin's done.

local path = ...
local file, why = io.open(path, "rb")

-- io.open's message starts with the path, which the plugin knows
if not file then
  return { why = tostring(why):sub(#path + 3) }
end

local words = 0

for line in file:lines() do
  for _ in line:gmatch("%S+") do
    words += 1
  end
end

file:close()
return { words = words }

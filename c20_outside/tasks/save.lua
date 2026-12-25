-- A worker's script, which writes a file on a thread of its own (OpenECS DESIGN 3.4). What it returns goes to the plugin's done: nothing, or why the
-- file is not written.

local input = ...
local file, why = io.open(input.path, "wb")

if not file then
  return why
end

local written, problem = file:write(input.text)
local closed, last = file:close()
return not (written and closed) and (problem or last) or nil

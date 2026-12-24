-- for the tests that export a canvas: whether an exported image is whole, as its header says how many bytes follow; nil if the file is not there
return function(path)
  local file = io.open(path, "rb")
  if not file then
    return nil
  end
  local image = file:read("*a")
  file:close()
  local header, width, height = image:match("^(P6\n(%d+) (%d+)\n255\n)")
  return header ~= nil and #image == #header + width * height * 3
end

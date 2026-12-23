-- the module that fails.lua needs

return {
  fail = function()
    error("The worker fails.")
  end,
}

-- A test that fails, which test_failing.lua runs. Its trace holds a function that the call gives no name.
return {
  preset = "preset_failing.lua",
  run = function(test)
    local calls = { test.popup }
    calls[1](1)
  end,
}

-- OpenECS runs itself on a test that fails, failing.lua: it exits with 1, and says why and where
return {
  preset = "preset_failing.lua",
  run = function(test)
    local folder = test.call("fs.folder", "executable")
    local program = folder .. (jit.os == "Windows" and "OpenECS.exe" or "OpenECS")
    local output, code = test.call("process.run", { program, "--test", folder .. "examples/s13_process/failing.lua" }, "", {}, "")
    test.match(code, 1, "the exit code of a test that fails, which wrote:\n" .. tostring(output))
    local trace = output:match("The test failed: .*") or output
    assert(trace:find("there is no shown popup 1", 1, true) and trace:find("failing.lua:6:", 1, true), "a test that fails says why and where:\n" .. trace)
  end,
}

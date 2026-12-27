-- the model has a cube's 8 vertices and 12 triangles, and the panel draws every frame; the badge's texture comes from inside its .glb file, and its animation moves it
return {
  preset = "preset.lua",
  run = function(test)
    -- gltf registers the models it reads as a kind of fs's, which tools such as the files panel ask (OpenECS-std DESIGN 10)
    test.match(test.call("fs.kindOf", "cube.glb"), { name = "gltf", label = "Model", extensions = { "gltf", "glb" } }, "gltf's kind")

    -- a path may hold any letters
    local other = "examples/s4_model/model/ignore.küp ☕.gltf"
    assert(test.call("fs.write", other, (assert(test.call("fs.read", "examples/s4_model/model/cube.gltf")))))
    assert(test.call("gltf.load", other))
    test.call("fs.remove", other)
    local none, why = test.call("gltf.load", other)
    test.match({ none == nil, why:match("a file is missing$") }, { true, "a file is missing" }, "a model that is not there")

    local state
    test.waitUntil(function()
      state = test.session().workspaces[1].windows[1].panels[1].state
      return state.drawn > 1
    end, 10, "the second frame")
    test.match({ state.vertices, state.triangles }, { 8, 12 }, "the cube")
    -- an image inside the model has no file, only its type
    test.match(state.texture, { mimeType = "image/png", width = 16, height = 16 }, "the texture inside the .glb")

    -- the badge's animation: a linear turn of 90 degrees a second, a step to the right at 2 seconds, and a cubic growth from 1 to 2 over 4 seconds
    local spin = state.spin
    test.match({ spin.name, spin.duration }, { "spin", 4 }, "the animation")
    local function near(a, b)
      return math.abs(a - b) < 0.001
    end
    test.match({ near(spin.early[1], 45), near(spin.early[2], 0), near(spin.late[1], -135), near(spin.late[2], 1) }, { true, true, true, true }, "the turn and the step")
    -- flat tangents give a smooth step: halfway in time is halfway in size
    test.match({ near(spin.middle[1], 180) or near(spin.middle[1], -180), near(spin.middle[3], 1.5) }, { true, true }, "the half turn and the growth")

    -- the arm's skin: a vertex on the tip turns with it, and one between the joints moves half as far
    local arm = state.arm
    local function at(point, x, y)
      return near(point[1], x) and near(point[2], y) and near(point[3], 0)
    end
    test.match({ arm.joints, at(arm.rest, 0.5, 2), at(arm.top, -1, 1.5), at(arm.middle, 0.25, 1.25) }, { 2, true, true, true }, "the skinned arm")
  end,
}

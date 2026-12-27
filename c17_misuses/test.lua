-- the core says what is wrong with each mistake, once, and disables the plugin that made them, whose panel shows the first one
return {
  preset = "preset.lua",
  run = function(test)
    -- a failure is not a mistake: the call gives nil and why
    test.match(test.call("clumsy.readClipboard"), "the clipboard holds no 'application/x-clumsy-drawing'", "why nothing is pasted")
    test.match(test.call("clumsy.lockPointer"), "", "a panel with the focus locks the pointer")
    test.call("ecs.layout.focusRight")
    test.match(test.call("clumsy.lockPointer"):find("the panel does not have the focus", 1, true) ~= nil, true, "why one without the focus cannot")
    test.match(test.misuses(), {}, "which no check reports")
    test.wait()
    test.match(test.panel(1).fault, nil, "and the plugin goes on")

    test.call("clumsy.makeMistakes")
    local said = test.misuses()
    test.match(said, {
      "bad field 'name' in a table given to 'registerType' (string expected, got nil)",
      [[bad field 'surface' in a table given to 'registerType' ("pixels" or "gpu" expected, got "GPU")]],
      "bad field 'draw' in a table given to 'registerType' (function expected, got string)",
      "bad field 'redrawOn' in a table given to 'registerType' (a list of strings expected)",
      "bad field 'stateVersion' in a table given to 'registerType' (a whole number of 32 bits, from 0, expected)",
      [[bad field 'side' in a table given to 'add' ("right" expected, got "left")]],
      "bad field 'label' in a table given to 'add' (a text, or a function that gives one, expected)",
      "bad field 'move' in a table given to 'register' (a table with a sig, the signature, and a fn, the function, expected)",
      "'clumsy.close' cannot be offered outside the tool with the signature void(handle<ecs.panel>): what is outside has no handles.",
      "'clumsy.write' cannot be offered outside the tool with the signature void(string): each of its parameters and outputs needs a name.",
      "'clumsy.copy' cannot be offered outside the tool with the signature void(string, string): two of its parameters, or two of its outputs, have the same name.",
      "bad field 'file' in a table given to 'start' (string expected, got number)",
      [[bad field 'filters' in a table given to 'show' (a list of filters expected, such as { name = "Images", pattern = "png;jpg" })]],
      "bad argument #3 to 'showMessage' (a list of strings expected)",
      "bad field 'onClick' in a table given to 'openMenu' (function expected, got string)",
      "a menu's entry is a table, but entry 1 is a string",
      [[bad field 'type' in a table given to 'openPopup' ("menu" or "tooltip" expected, got "window")]],
      "bad field 'width' in a table given to 'openPopup' (number expected, got string)",
      "bad field 'draw' in a table given to 'openPopup' (function expected, got nil)",
      [[bad field 'type' in a table given to 'declare' ("bool", "integer", "number", "string", "choice", "key", "list", "table", "color", "path" or "folder" expected, got "colour")]],
      "Setting 'clumsy.look' is not declared: a choice needs choices.",
      "Setting 'clumsy.grid' is already declared.",
      "bad argument #1 to 'switch' (a workspace's number, from 1 to 10, expected)",
      "bad argument #1 to 'getName' (a workspace's number, from 1 to 10, expected)",
    }, "what the core says of the mistakes in Lua")
    test.match(#said, 24, "each mistake in Lua once")
    test.wait()
    test.match(test.panel(1).fault:find("bad field 'name'", 1, true), 1, "the first shows in the panel's place")

    test.call("clumsy_c.makeMistakes")
    said = test.misuses()
    test.match(said, {
      "ECSTimer_Start needs function != nullptr",
      "ECSTimer_Start needs retTimer != nullptr",
      "ECSEvent_Subscribe needs name != nullptr",
      "ECSPanelType_Register needs desc != nullptr",
      "ECSPlugin_Register needs desc != nullptr",
      "ECSDialog_Show needs desc != nullptr && desc->Done != nullptr",
      "ECSPlugins_Enable needs name != nullptr",
      "ECSDialog_Show needs desc->filters[i].name != nullptr && desc->filters[i].pattern != nullptr",
      "ECSDialog_ShowMessage needs buttons[i] != nullptr",
      "ECSPanel_AcceptDrops needs types[i] != nullptr",
      "ECSTimer_Start needs seconds > 0.0 || (seconds == 0.0 && !repeat)",
      "ECSDialog_Show needs desc->type <= ECSDialogType_OpenFolder",
      "Setting 'clumsy_c.color' is not declared: its type is none of ECSSettingType's.",
      "Setting 'clumsy_c.look' is not declared: a choice needs choices.",
      "Setting 'clumsy_c.grid' is already declared.",
      "Plugin 'clumsy_c' has no function 'count' to offer; it is registered first.",
      "ECSGpu_CreateBuffer needs usage != ECSGpuBufferUsage_Indices || bytes.size % sizeof(u32) == 0",
      "ECSGpu_CreateShader needs desc->samplerCount <= (desc->stage == ECSGpuStage_Fragment ? 1 : 0)",
      "A workspace's number is from 1 to 10, not 11.",
      "A workspace's number is from 1 to 10, not 0.",
    }, "what the core says of the mistakes in C")
    test.match(#said, 20, "each mistake in C once")
    test.wait()
    test.match(test.panel(2).fault, "ECSTimer_Start needs function != nullptr", "the first of C")
  end,
}

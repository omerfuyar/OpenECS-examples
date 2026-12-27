-- What a server must also do: every type, an older program that starts with initialize, messages that are wrong, a call that is cancelled, and a tool that
-- quits by itself (OpenECS-std DESIGN 36)

local checks = dofile("examples/s28_mcp/checks.lua")

return {
  preset = "preset_test.lua",
  run = function(test)
    local agent = checks.start(test, "preset_ways.lua")

    -- the schema of each type
    local schemas = {}

    for _, tool in ipairs(assert(agent.ask("tools/list")).tools) do
      schemas[tool.name] = tool
    end

    local properties = schemas.ways_back.inputSchema.properties
    test.match(properties, {
      on = { type = "boolean" }, count = { type = "integer" }, big = { type = "integer" }, ratio = { type = "number" }, exact = { type = "number" },
      tint = { type = "string" }, text = { type = "string", description = "Any text" }, words = { type = "array", items = { type = "string" } }, any = {},
      point = { type = "object", properties = { x = { type = "number" }, marks = { type = "array", items = { type = "integer" }, minItems = 2, maxItems = 2 } } },
      pair = { type = "array", items = { type = "number" }, minItems = 2, maxItems = 2 },
    }, "the types")

    -- an argument that may be left out is not required
    test.match(schemas.ways_back.inputSchema.required, { "count", "big", "ratio", "exact", "tint", "text", "words", "point", "pair" }, "what a call needs")
    test.match(schemas.ways_bytes, {
      description = "Gives back bytes, and a full path\nGives result: The bytes\nGives full: Its full path",
      inputSchema = { properties = { path = { description = "A file; a relative path starts at the folder where the tool was started" } } },
    }, "a path")

    -- the values that a call gets are those that it gives
    local values = {
      on = true, count = -7, big = 9007199254740992, ratio = 0.5, exact = 0.1, tint = "#102030FF", text = "çay ☕\n\"", words = { "a", "b" },
      any = { 1, { deep = true } }, point = { x = 1.5, y = -2, marks = { 3, 4 } }, pair = { 5, 6 },
    }
    test.match(agent.call("ways_back", values).structuredContent, values, "every type")

    -- bytes: a text, a sound's file, and those that are neither; beside them, what else the function gives
    local function bytes(data)
      return agent.call("ways_bytes", { bytes = (test.call("parse.base64.write", data)), path = "notes.txt" })
    end

    local text = bytes("a text")
    test.match(text.content[2], { type = "text", text = "a text" }, "bytes that are a text")
    test.match(text.content[1].text:find('^{"full":".*/examples/s28_mcp/notes%.txt"}$'), 1, "a path starts where the tool was started")
    test.match(bytes("RIFF\0\0\0\0WAVEfmt ").content[2], { type = "audio", mimeType = "audio/wav" }, "bytes that are a sound")
    test.match(bytes("\0\xff").content[2], { type = "resource", resource = { uri = "result:result", mimeType = "application/octet-stream", blob = "AP8=" } }, "other bytes")

    -- what a call may do wrong, which its agent reads
    local function fails(name, arguments, why)
      test.match(agent.call(name, arguments), { isError = true, content = { { type = "text", text = why } } }, "why " .. name .. " failed")
    end

    fails("ways_bytes", { bytes = "?", path = "" }, "the argument 'bytes' of 'ways.bytes' cannot be read: base64: character 1 is not one of its own")
    fails("ways_number", { number = "many" }, "the argument 'number' of 'ways.number' is not of the type double")
    test.match(agent.call("ways_number", { number = 0 }).content[1].text:find("^what 'ways%.number' gave cannot be written: "), 1, "a number that JSON has not")
    test.match(agent.call("ways_raise").content[1].text:match("it broke$"), "it broke", "a function that raises an error")
    test.match(agent.call("ways_nothing"), { content = { { text = "null" } }, structuredContent = {} }, "a call that gives nil")
    test.match(agent.call("ways_nothing", { any = false }), { content = { { text = "false" } }, structuredContent = { result = false } }, "a call that gives false")

    -- two functions whose names are one with _ in place of the point
    test.match({ agent.call("ways_a_b_c").content[1].text, agent.call("ways_a_b_c_2").content[1].text }, { "1", "2" }, "two names that are one")

    -- what is wrong with a request itself is an error of the protocol
    local function refused(code, message, method, parameters)
      local result, problem = agent.ask(method, parameters)
      test.match({ result == nil, problem.code, problem.message }, { true, code, message }, "a refused " .. method)
      return problem
    end

    refused(-32601, "no method 'prompts/list'", "prompts/list")
    refused(-32602, "no tool has the name 'mcp_serve'", "tools/call", { name = "mcp_serve" })
    refused(-32602, "a call's arguments are an object", "tools/call", { name = "ways_raise", arguments = "none" })
    refused(-32602, "no resource has the address 'file:///etc/passwd'", "resources/read", { uri = "file:///etc/passwd" })
    test.match(agent.ask("resources/list"), { resources = {} }, "a tool without files")
    test.match(agent.ask("resources/templates/list"), { resourceTemplates = {} }, "no templates")
    local meta = agent.meta
    agent.meta = { ["io.modelcontextprotocol/protocolVersion"] = "1900-01-01", ["io.modelcontextprotocol/clientCapabilities"] = {} }
    test.match(refused(-32022, "Unsupported protocol version", "tools/list").data, { supported = { "2026-07-28" }, requested = "1900-01-01" }, "another version")
    agent.meta = { ["io.modelcontextprotocol/protocolVersion"] = { 1 }, ["io.modelcontextprotocol/clientCapabilities"] = {} }
    refused(-32022, "Unsupported protocol version", "tools/list")
    agent.meta = {}
    local needs = "a request names its io.modelcontextprotocol/protocolVersion and its io.modelcontextprotocol/clientCapabilities in _meta, or comes after initialize"
    refused(-32602, needs, "tools/list")
    agent.meta = meta

    -- so are lines that are no message; blank lines, answers of nobody's question and what wants no answer say nothing
    for line, code in pairs({ ["{"] = -32700, ["null"] = -32700, ["[]"] = -32600, ['{"id":1}'] = -32600, ['{"id":{},"method":"ping"}'] = -32600 }) do
      agent.write(" \r\n" .. '{"jsonrpc":"2.0","method":"notifications/initialized"}\n' .. line .. "\r\n")
      local answer = agent.read()
      test.match({ answer.error.code, answer.id == nil, agent.last:find('"id":null', 1, true) ~= nil }, { code, true, true }, "the line " .. line)
    end

    -- a call that is cancelled is not answered, and the end does not wait for it; an id may be a text
    agent.write('{"jsonrpc":"2.0","id":"long","method":"tools/call","params":{"name":"ways_wait","_meta":'
      .. test.call("parse.json.write", meta, false) .. '}}\n{"jsonrpc":"2.0","method":"notifications/cancelled","params":{"requestId":"long"}}\n')

    -- nothing changes that the server tells of, so a request to hear of changes stays open
    agent.write(('{"jsonrpc":"2.0","id":"changes","method":"subscriptions/listen","params":{"_meta":%s,"notifications":{"toolsListChanged":true}}}\n')
      :format((test.call("parse.json.write", meta, false))))
    test.match(agent.read(), {
      method = "notifications/subscriptions/acknowledged",
      params = { _meta = { ["io.modelcontextprotocol/subscriptionId"] = "changes" }, notifications = {} },
    }, "a request to hear of changes")

    -- a call runs to its end when the input ends first, also one whose line has no end
    agent.write(('{"jsonrpc":"2.0","id":0.5,"method":"tools/call","params":{"name":"ways_a_b_c","_meta":%s}}'):format((test.call("parse.json.write", meta, false))))
    test.match((agent.finish(true)), 0, "the end of the tool")
    test.match({ #agent.lines, agent.read().id }, { 1, 0.5 }, "the last call")

    -- a program of before agrees on the version first, and names it no more
    local old = checks.start(test, "preset_ways.lua")
    old.meta = nil
    test.match(old.ask("ping"), {}, "a ping before anything else")
    test.match(old.ask("initialize", { protocolVersion = "2025-06-18", capabilities = {}, clientInfo = { name = "old", version = "1" } }), {
      protocolVersion = "2025-06-18",
      capabilities = { tools = {} },
      serverInfo = { name = "Ways", version = "0.1.0" },
    }, "an older version")
    old.write('{"jsonrpc":"2.0","method":"notifications/initialized"}\n')
    test.match(#old.ask("tools/list").tools, 9, "the tools for an older program")
    test.match(old.call("ways_a_b_c").content, { { text = "1" } }, "a call of an older program")
    test.match(old.ask("initialize", { protocolVersion = "2020-01-01" }).protocolVersion, "2025-11-25", "the newest of the older versions, for one that is unknown")

    -- a tool that quits ends, though its input stays open, and answers what still ran
    local quitting = assert(old.ask("tools/call", { name = "ways_quit" }))
    test.match(quitting.isError, true, "a call that quits the tool")
    test.match((old.finish(false)), 1, "a tool that quits")
  end,
}
